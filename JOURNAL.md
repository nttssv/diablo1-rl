# Nhật ký dự án

Ghi lại những gì đã làm, số đo được và các quan sát. Mục mới thêm ở cuối.

## 13/12/2026 — Cài đặt và lượt huấn luyện đầu tiên

### Vì sao chọn Diablo 1

Mục tiêu là học RL trên một game nhập vai hành động. Game online (Path of Exile 2, Diablo IV) bị loại vì điều khoản
cấm tự động hoá và vì bot ảnh hưởng tới người chơi khác. Diablo 1 qua DevilutionX chơi đơn, offline, có mã nguồn,
chạy được không cần hiển thị và nhanh hơn thời gian thật — đúng những thứ RL cần.

### Dự án có sẵn đã tìm thấy

- [rouming/DevilutionX-AI](https://github.com/rouming/DevilutionX-AI): môi trường Gymnasium + pipeline PPO cho
  Diablo 1. Tác giả công bố agent (RL kết hợp bộ giám sát viết bằng luật) xuống trung bình tầng 5,5 và sâu nhất
  tầng 9 trong 97 lượt chơi một mạng. Đây là nền của dự án này.
- [Diabolically-Handsome/AlphaDiablo](https://github.com/Diabolically-Handsome/AlphaDiablo): quyết định cấp cao do
  mô hình ngôn ngữ 24 tỷ tham số đưa ra; cần GPU rời nên không chạy được trên máy này.

Các con số trên do tác giả tự công bố, chưa được kiểm chứng ở đây.

### Máy dùng

Apple M4 (10 nhân), 16 GB RAM, macOS 15.5. Docker Desktop được cấp 10 nhân và khoảng 8 GB RAM.
Mã nguồn và dữ liệu nằm trên ổ ngoài định dạng exFAT.

### Những vấn đề gặp phải và cách xử lý

| Vấn đề | Nguyên nhân | Cách xử lý |
|---|---|---|
| Không biên dịch thẳng trên macOS được | Engine và phía Python dùng futex, `/proc`, ký hiệu của GNU linker và gdb — chỉ có trên Linux | Chạy trong container Linux arm64 |
| Image gốc không dùng được | Dựa trên CUDA/NVIDIA | Viết `Dockerfile.arm64` dựa trên Ubuntu 24.04, chỉ dùng CPU |
| `ai/futex.py` sai trên ARM | Số syscall futex viết cứng cho x86-64 (202); trên aarch64 là 98 | Vá để chọn theo kiến trúc CPU |
| `docker build` lỗi `failed to xattr ._…` | macOS tạo file `._*` trên exFAT | Dựng từ một bản sao sạch trên ổ trong |
| Chế độ đồ hoạ dừng ở menu chính | Engine chỉ tự bỏ qua menu khi chạy không hiển thị | Script gửi phím Enter bằng `xdotool` cho tới khi vào hầm ngục |
| `play-ai` báo thiếu `status.pt` | Mô hình chưa lưu bản nào | Bản game có đồ hoạ chờ tới khi có bản lưu đầu tiên |

### Đo tốc độ huấn luyện

Môi trường `Diablo-ClearAllLevels-v17`, tầng 1–4, chỉ dùng CPU.

| Cấu hình | Tốc độ |
|---|---|
| `cnn32expert`, embedding 512, 4 bản game | 24 bước/giây |
| `cnn32expert`, embedding 512, 8 bản game | 33 bước/giây |
| `cnn3`, embedding 128, 8 bản game | khoảng 117 bước/giây |
| `cnn3`, embedding 128, 32 bản game | khoảng 125 bước/giây |

Tăng số bản game từ 8 lên 32 gần như không làm nhanh hơn, nên chỗ nghẽn không nằm ở game. Kết quả đo chi tiết một
lượt 10.240 bước (cProfile, tổng 102 giây):

- Thu thập kinh nghiệm từ 32 bản game: 9,4 giây (khoảng 1.100 bước/giây).
- Cập nhật mạng nơ-ron (PPO): 72 giây cho hai lần cập nhật, trong đó 53 giây là lan truyền ngược trên CPU.

Kết luận: tốc độ bị giới hạn bởi việc tính mạng nơ-ron bằng CPU trong Docker. Mạng `cnn32expert` mà tác giả dùng
quá nặng cho máy này, nên lượt huấn luyện dùng `cnn3` với embedding 128.

### Lượt huấn luyện `live1`

Bắt đầu khoảng 13:44 (giờ Singapore), từ con số không, không học bắt chước trước.

- Tầng 1, 16 bản game song song, PPO, `cnn3`, embedding 128, recurrence 32
- 160 bước mỗi bản game cho mỗi lần cập nhật, batch 2.560, lưu mô hình sau mỗi 2 lần cập nhật
- Tắt Butcher và phép thuật (`--no-butcher --no-spells`), mục tiêu 20 triệu bước

| Lần cập nhật | Bước đã học | Bước/giây | Thời gian | Phần thưởng TB mỗi ván | Tỉ lệ qua tầng | Bước TB mỗi ván | Entropy |
|---|---|---|---|---|---|---|---|
| 1 | 2.560 | 106 | 24 giây | −11,3 | 0% | 19 | 2,96 |
| 2 | 5.120 | 106 | 48 giây | −26,4 | 0% | 98 | 2,88 |
| 4 | 10.240 | 80 | 2 phút 5 giây | −52,2 | 0% | 315 | 2,77 |
| 6 | 15.360 | 72 | 3 phút 27 giây | −47,2 | 0% | 287 | 2,43 |
| 8 | 20.480 | 75 | 4 phút 44 giây | −48,6 | 0% | 355 | 2,26 |
| 10 | 25.600 | 69 | 6 phút 1 giây | −36,3 | 0% | 242 | 2,13 |
| 12 | 30.720 | 77 | 7 phút 19 giây | −43,4 | 0% | 376 | 2,14 |

Lượt đánh giá gần nhất (16 ván): tỉ lệ qua tầng 6,2%, phần thưởng trung bình −27,8.

### Quan sát

- **Tốc độ giảm từ khoảng 106 xuống khoảng 70 bước/giây** sau khi bản game có đồ hoạ và các lượt đánh giá bắt đầu
  chạy song song, vì chúng chia CPU với phần huấn luyện.
- **Phần thưởng trung bình giảm trong vài lần cập nhật đầu** (−11 xuống −52). Đây chưa phải là AI chơi tệ đi: các
  ván đầu rất ngắn (19 bước) nên chưa kịp tích điểm phạt; khi ván dài ra (300+ bước) thì điểm phạt đi lung tung
  cộng dồn nhiều hơn. Cần thêm dữ liệu mới biết xu hướng thật.
- **Entropy giảm đều từ 2,96 xuống 2,14.** Mức 2,96 gần với chọn ngẫu nhiên đều trong 20 hành động (ln 20 ≈ 3,0),
  nên mô hình đang bớt ngẫu nhiên và bắt đầu ưu tiên một số hành động.
- **Trên màn hình**, nhân vật Warrior đi lung tung ở tầng 1. Nhật ký ván đấu cho thấy nó hay bị phạt vì bấm phép
  không có (`Unavailable ChargedBolt spell, R -0.20`) và đi mà không khám phá ô mới (`Movement penalty, R -0.03`),
  thỉnh thoảng được thưởng vì khám phá (`Explore tiles, R 0.05`).
- Mới 30.720 bước, tức quá sớm để kết luận. Tác giả gốc cần hàng chục triệu bước và phải học bắt chước trước.

![Nhân vật do AI điều khiển ở tầng 1](docs/screenshot-tang1.png)

### Việc tiếp theo

1. Để `live1` chạy vài giờ rồi xem lại biểu đồ phần thưởng và tỉ lệ qua tầng.
2. Thử đường tác giả đã đi: tạo ván mẫu bằng bot (`demos-il`), học bắt chước (`train-il`), rồi mới chạy PPO.
3. Tải mô hình huấn luyện sẵn của tác giả để có mốc so sánh (lần tải đầu chưa xong).
4. Cân nhắc mua Diablo để có `DIABDAT.MPQ` và đủ 16 tầng.

## 13/12/2026 — Thí nghiệm 1: PPO so với A2C

### Kết thúc lượt `live1`

`live1` được dừng ở 84.480 bước sau 21 phút (trung bình khoảng 66 bước/giây) để nhường máy cho thí nghiệm. Bản lưu vẫn
còn và có thể chạy tiếp bằng `start-all.sh live1`. Ở những lần cập nhật cuối, tỉ lệ qua tầng trong huấn luyện nhích
lên khoảng 6%, nhưng mỗi lần chỉ tính trên vài ván nên chưa có ý nghĩa.

### Câu hỏi

PPO thêm được gì so với A2C, thuật toán nền mà nó cải tiến?

### Hai thuật toán khác nhau ở đâu

| | A2C | PPO |
|---|---|---|
| Dùng mỗi lô kinh nghiệm | Một lần | 4 lượt |
| Giới hạn mức thay đổi chính sách | Không | Kẹp tỉ lệ xác suất mới/cũ trong ±20% |
| Bộ tối ưu (theo mã của dự án gốc) | RMSprop | Adam |

Vì bộ tối ưu cũng khác, đây là so sánh hai thuật toán trọn gói; nó chưa tách riêng được tác dụng của việc dùng lại
dữ liệu hay của phép kẹp.

### Dự đoán trước khi chạy

- Tính theo số bước, PPO học được nhiều hơn từ cùng lượng kinh nghiệm.
- Tính theo thời gian thật, A2C chạy được nhiều bước hơn mỗi giây vì mỗi lô chỉ tính một lần. Trên máy này, nơi
  việc tính mạng nơ-ron là chỗ nghẽn, lợi thế đó có thể bù lại phần nào.
- Đường của A2C giật hơn.

### Cấu hình

Giống nhau ở cả hai: tầng 1, mạng `cnn3` embedding 128 có LSTM, 8 bản game, 320 bước mỗi bản game cho mỗi lần cập
nhật (2.560 bước), recurrence 32, tốc độ học 0,001, seed 0, 4 luồng CPU cho mỗi mô hình, đánh giá 8 ván trên 4 bản
game riêng. Riêng PPO: batch 2.560, 4 epoch. Lệnh đầy đủ ở `view/exp1-ppo-vs-a2c.sh`.

Trang theo dõi được viết lại để vẽ nhiều mô hình trên cùng biểu đồ, xem theo số bước hoặc theo thời gian, và chọn
mô hình nào chơi trên màn hình game.

### Số liệu đầu tiên (khoảng 1,5 phút sau khi bắt đầu)

| Mô hình | Lần cập nhật | Bước đã học | Bước/giây | Phần thưởng TB mỗi ván |
|---|---|---|---|---|
| PPO | 2 | 5.120 | 61 | −51,5 |
| A2C | 4 | 10.240 | 121 | khoảng −45 |

Mới xác nhận được một điều: A2C chạy nhanh gấp đôi PPO tính theo bước/giây, đúng như dự đoán. Chưa có gì để nói về
chất lượng học.

### Phát hiện về bộ nhớ

- Một lượt huấn luyện với cấu hình mặc định chiếm khoảng 5 GB trong 7,6 GB cấp cho Docker, vì phần đánh giá mặc
  định mở 64 bản game riêng. Thí nghiệm này giảm xuống 4 bản mỗi mô hình.
- Mỗi tiến trình huấn luyện chính vẫn dùng khoảng 2,4 GB. Với hai mô hình, Docker còn trống khoảng 1,5 GB, nên
  muốn chạy ba mô hình cùng lúc phải tăng bộ nhớ cấp cho Docker.

### Cần xem lại sau

Kết quả chỉ có ý nghĩa sau vài trăm nghìn bước. Khi đó ghi lại: phần thưởng và tỉ lệ qua tầng của mỗi mô hình tại
cùng số bước và tại cùng thời điểm, và mô hình nào có đường ổn định hơn. Một lần chạy mỗi thuật toán là quá ít để
kết luận chắc chắn; kết quả RL thay đổi nhiều theo seed.
