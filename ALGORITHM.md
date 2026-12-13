# Thuật toán đang dùng

Tài liệu này mô tả thuật toán của lượt huấn luyện `live1`, đọc từ mã nguồn
[DevilutionX-AI](https://github.com/rouming/DevilutionX-AI) (commit `224f2af`) và từ bản mô hình đã lưu.
Toàn bộ thuật toán là của dự án gốc; ở đây chỉ chọn cấu hình.

Tóm tắt: **PPO (Proximal Policy Optimization) với mạng actor-critic có bộ nhớ LSTM**, học từ trạng thái game
dạng số (không dùng ảnh màn hình), 16 bản game chạy song song.

## 1. Bài toán

Mỗi bước, AI nhận một quan sát, chọn một hành động, rồi nhận điểm thưởng. Một bước bằng 10 nhịp game
(khoảng nửa giây thời gian thật). Mục tiêu của AI là tối đa hoá tổng điểm thưởng có chiết khấu của cả ván.

Môi trường: `Diablo-ClearAllLevels-v17`, tầng 1, nhân vật Warrior, tắt Butcher và phép thuật.

### Quan sát (thứ AI nhìn thấy)

| Phần | Kích thước | Nội dung |
|---|---|---|
| Lưới quanh nhân vật | 21 × 21 ô × 19 kênh | Mỗi kênh là một thuộc tính của ô: tường, cửa, quái, đồ rơi, rương, cầu thang, đã khám phá, đang trong tầm nhìn… |
| Thuộc tính quái | 21 × 21 ô × 9 kênh | Tỉ lệ máu, cấp, tốc độ đi và đánh, kháng phép, đánh xa hay gần; chỉ có ở ô đang nhìn thấy |
| Chỉ số chung | 46 số | Máu, mana, hướng nhìn, sức mạnh/nhanh nhẹn/thể lực, sát thương vũ khí, giáp, số bình máu, tầng, cấp |

Hai phần lưới được ghép thành một "ảnh" 21 × 21 × 28 kênh. AI chỉ thấy bán kính 10 ô quanh mình, nên phần còn lại
của bản đồ phải được khám phá và ghi nhớ.

### Hành động

20 hành động rời rạc: đi theo 8 hướng, đứng yên, hành động chính (đánh), hành động phụ (mở rương/cửa, nhặt đồ),
hồi máu, hồi mana, và 7 phép. Trong cấu hình này phép bị tắt, nên 7 hành động phép luôn bị phạt.

### Phần thưởng

| Sự kiện | Điểm |
|---|---|
| Qua tầng | +40 |
| Chết | −20 |
| Bị kẹt (300 bước không tiến triển), hết giờ, hoặc lùi về tầng trước | −25 |
| Khám phá ô mới | +0,05 |
| Đánh trúng quái / giết quái | +0,15 / +0,10 |
| Nhặt đồ, kích hoạt vật thể | +0,08 |
| Dùng bình máu đúng lúc (máu dưới 90%) | +0,05 |
| Bước đi không có gì mới | −0,025 |
| Mất máu | −5 × (máu mất / máu tối đa) |
| Đánh hoặc mở vào chỗ trống | −0,15 |
| Dùng bình máu sai lúc hoặc không có bình | −0,10 |
| Bấm phép không dùng được | −0,20 |

Bảng đầy đủ nằm trong README của dự án gốc.

## 2. Mạng nơ-ron

Một mạng duy nhất, hai đầu ra, tổng cộng **1.343.189 tham số** (đếm từ bản đã lưu).

```
lưới 21×21×28 ──► CNN3 ──► vector 128 ─┐
                                        ├─► LSTM (128) ──┬─► actor:  128 → 64 → 20 hành động (xác suất)
46 chỉ số ──► Linear + ReLU ──► 64 ────┘                └─► critic: 128 → 64 → 1 (giá trị trạng thái)
```

| Khối | Cấu trúc | Tham số |
|---|---|---|
| **CNN3** (đọc bản đồ) | 5 lớp tích chập 3×3 với BatchNorm và ReLU: 28→64, 64→128 (giảm nửa kích thước), 128→128, 128→256 (giảm nửa), 256→256; lấy trung bình toàn lưới; Linear 256→128 | 1.157.440 |
| **Nhánh chỉ số** | Linear 46→64, ReLU | 3.008 |
| **LSTM** (bộ nhớ) | Đầu vào 192 (128 + 64), trạng thái ẩn 128 | 164.864 |
| **Actor** (chọn hành động) | Linear 128→64, ReLU, Linear 64→20 | 9.556 |
| **Critic** (đánh giá tình thế) | Linear 128→64, ReLU, Linear 64→1 | 8.321 |

- **Actor** cho ra xác suất của 20 hành động. Khi huấn luyện, hành động được rút ngẫu nhiên theo xác suất đó,
  nên AI vẫn thử những thứ nó chưa ưa.
- **Critic** ước lượng tổng điểm AI sẽ nhận được từ trạng thái hiện tại. Nó không điều khiển nhân vật; nó dùng để
  biết một hành động tốt hơn hay tệ hơn mong đợi.
- **LSTM** giữ trí nhớ giữa các bước (đã đi qua đâu, vừa thấy gì), vì quan sát chỉ có 21 × 21 ô.

Tác giả gốc dùng `cnn32expert` với embedding 512 (có thêm self-attention và FiLM). Mạng đó chạy quá chậm trên CPU
của máy này (24–33 bước/giây), nên ở đây dùng `cnn3` với embedding 128.

## 3. Vòng lặp PPO

Mỗi lần cập nhật gồm hai pha.

### Pha 1 — Thu thập kinh nghiệm

16 bản game, mỗi bản chơi 160 bước bằng chính sách hiện tại: 16 × 160 = **2.560 bước**. Mỗi bước lưu lại quan sát,
hành động đã chọn, xác suất của hành động đó, điểm thưởng, giá trị critic dự đoán và trạng thái LSTM.

### Pha 2 — Tính advantage (GAE)

Advantage trả lời câu hỏi: hành động này tốt hơn hay tệ hơn mức critic mong đợi bao nhiêu? Tính lùi từ bước cuối:

```
δ_t = r_t + γ · V(s_{t+1}) − V(s_t)
A_t = δ_t + γ · λ · A_{t+1}
R_t = A_t + V(s_t)            (mục tiêu để dạy critic)
```

với γ = 0,99 (chiết khấu) và λ = 0,95. Khi ván kết thúc thì chuỗi bị cắt tại đó.

### Pha 3 — Cập nhật mạng

Lặp 4 lượt (epoch) trên cùng 2.560 bước. Dữ liệu được cắt thành 80 đoạn liên tiếp, mỗi đoạn 32 bước, để LSTM học
qua thời gian (truncated BPTT). Hàm mất mát gồm ba phần:

```
tỉ lệ       ρ = π_mới(a|s) / π_cũ(a|s)
chính sách  L_π = − trung bình[ min( ρ·A ,  clip(ρ, 1−ε, 1+ε)·A ) ]
giá trị     L_V = trung bình[ max( (V − R)² , (V_clip − R)² ) ]
entropy     H   = độ ngẫu nhiên của phân phối hành động

L = L_π − 0,01 · H + 0,5 · L_V
```

- **Phần chính sách** tăng xác suất của hành động có advantage dương và giảm của hành động có advantage âm.
  Phép `clip` với ε = 0,2 là ý tưởng cốt lõi của PPO: không cho chính sách mới lệch quá 20% so với chính sách đã
  thu thập dữ liệu, nhờ đó một lô dữ liệu xấu không phá hỏng những gì đã học.
- **Phần giá trị** dạy critic dự đoán đúng hơn, cũng có kẹp ε để không thay đổi quá nhanh.
- **Phần entropy** thưởng cho sự ngẫu nhiên, giữ cho AI tiếp tục thử hành động mới thay vì sớm dính vào một thói quen.

Sau đó gradient được cắt ở chuẩn 0,5 và tối ưu bằng Adam. Trong mã, advantage được dùng trực tiếp, không chuẩn hoá.

### Song song với huấn luyện

- Sau mỗi lần cập nhật có một lượt **đánh giá** 16 ván trên các bản game riêng; bản mô hình có tỉ lệ qua tầng cao
  nhất được giữ lại làm "bản tốt nhất".
- Cứ 2 lần cập nhật thì lưu mô hình một lần; bản game có đồ hoạ nạp bản lưu này.

## 4. Siêu tham số của `live1`

| Tham số | Giá trị | Nguồn |
|---|---|---|
| Thuật toán | PPO | mặc định |
| Số bản game song song | 16 | chọn |
| Bước mỗi bản game mỗi lần cập nhật | 160 | chọn |
| Kích thước batch | 2.560 (80 đoạn × 32 bước) | chọn |
| Độ dài đoạn cho LSTM (recurrence) | 32 | chọn |
| Số epoch mỗi lần cập nhật | 4 | mặc định |
| Tốc độ học (Adam) | 0,001, không giảm dần | mặc định |
| Chiết khấu γ | 0,99 | mặc định |
| GAE λ | 0,95 | mặc định |
| Ngưỡng kẹp ε | 0,2 | mặc định |
| Hệ số entropy | 0,01 | mặc định |
| Hệ số mất mát giá trị | 0,5 | mặc định |
| Cắt gradient | 0,5 | mặc định |
| Mạng | `cnn3`, embedding 128 | chọn |
| Nhịp game mỗi bước | 10 | mặc định |
| Bán kính quan sát | 10 ô | mặc định |
| Mục tiêu | 20 triệu bước | chọn |

Lệnh đầy đủ nằm trong `view/start-all.sh`.

## 5. Khác với cách tác giả gốc huấn luyện

| | Tác giả gốc | `live1` |
|---|---|---|
| Khởi đầu | Học bắt chước một bot (50.000 ván mẫu, 150 triệu bước), rồi dạy riêng critic, rồi mới PPO | PPO từ con số không |
| Mạng | `cnn32expert`, embedding 512 | `cnn3`, embedding 128 |
| Quy mô | 256 bản game, 2 GPU, batch 40.960 | 16 bản game, CPU, batch 2.560 |
| Recurrence | 160 | 32 |
| Tốc độ học / entropy | 0,0001 / 0,015 | 0,001 / 0,01 |
| Tầng | 1–16, chỉ số nhân vật được nâng theo tầng | Chỉ tầng 1 |

Tác giả ghi rằng RL thuần từ con số không không tiến bộ được ở phần khám phá, nên `live1` nên được xem là mốc so
sánh ban đầu chứ chưa phải cách huấn luyện tốt nhất.

## 6. Phần không phải học máy

Khi chơi trọn game bằng lệnh `agent-ai`, dự án gốc bọc mô hình trong một bộ giám sát viết bằng luật: quản lý đồ,
cộng điểm chỉ số, sửa đồ, và tìm đường tới cầu thang bằng BFS. Lượt `live1` không dùng phần này; mô hình tự quyết
định mọi hành động trong tầng.
