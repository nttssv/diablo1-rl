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

### Kết quả sau 71 phút (A2C đạt 1 triệu bước)

Số liệu là trung bình theo từng đoạn của nhật ký huấn luyện (`python /view/summary.py exp1-ppo exp1-a2c`).

**A2C** — 1.011.200 bước, 395 lần cập nhật:

| Bước đã học | Phút | Phần thưởng TB mỗi ván | Tỉ lệ qua tầng | Bước TB mỗi ván | Entropy |
|---|---|---|---|---|---|
| 125.440 | 15 | −36,1 | 0,8% | 372 | 1,68 |
| 250.880 | 27 | −36,6 | 1,0% | 467 | 1,61 |
| 504.320 | 43 | −38,7 | 1,0% | 564 | 1,93 |
| 757.760 | 57 | −45,3 | 1,8% | 775 | 2,15 |
| 1.011.200 | 71 | −41,3 | 1,2% | 701 | 2,01 |

**PPO** — dừng ở 143.360 bước sau 32 phút (xem sự cố bên dưới):

| Bước đã học | Phút | Phần thưởng TB mỗi ván | Tỉ lệ qua tầng | Bước TB mỗi ván | Entropy |
|---|---|---|---|---|---|
| 17.920 | 5 | −53,0 | 1,6% | 343 | 2,81 |
| 71.680 | 17 | −34,3 | 1,6% | 346 | 2,23 |
| 107.520 | 24 | −45,4 | 0,0% | 552 | 1,72 |
| 143.360 | 32 | −43,5 | 0,0% | 550 | 1,16 |

Các lượt đánh giá riêng: PPO 0% qua tầng (28 lượt), A2C 0,6% (40 lượt gần nhất).

### Đối chiếu với dự đoán

| Dự đoán | Kết quả |
|---|---|
| A2C chạy nhiều bước hơn mỗi giây | Đúng: khoảng 149 so với 73 bước/giây khi cả hai cùng chạy |
| PPO học được nhiều hơn từ cùng số bước | Không thấy: ở khoảng 143.000 bước PPO đạt −43,5, A2C khoảng −36; chênh lệch nằm trong mức nhiễu |
| Đường của A2C giật hơn | Không thấy: PPO dao động mạnh hơn trong đoạn đã chạy |

### Kết luận

**Không thuật toán nào học được cách qua tầng.** Sau 1 triệu bước, A2C vẫn ở mức 1–2% qua tầng khi huấn luyện và
dưới 1% khi đánh giá, phần thưởng không cải thiện (−36 lúc đầu, −41 lúc cuối). Thay đổi duy nhất rõ ràng là ván
dài gần gấp đôi (372 lên 701 bước): AI sống lâu hơn nhưng không tiến gần hơn tới việc hoàn thành tầng.

Thống kê sự kiện giải thích vì sao. Trong 650 ván của A2C ở giai đoạn đầu: mỗi ván có 331 bước đi không khám phá
được gì so với 24 lần khám phá ô mới và 1,5 con quái bị giết; 51% ván kết thúc do chết, 43% do kẹt, 0,9% qua tầng.
Phần thưởng +40 khi qua tầng hiếm tới mức AI gần như không bao giờ gặp, nên không có tín hiệu để học từ nó.

Bài học: với phần thưởng thưa như vậy, đổi thuật toán cập nhật (A2C hay PPO) không giải quyết được vấn đề. Điều này
khớp với ghi chú của tác giả gốc rằng RL thuần từ con số không không vượt qua được phần khám phá, và là lý do thí
nghiệm tiếp theo nên là học bắt chước trước.

Giới hạn của thí nghiệm: mỗi thuật toán chỉ chạy một lần với một seed, PPO chỉ có 143.000 bước, và hai thuật toán
dùng bộ tối ưu khác nhau. Kết quả đủ để thấy cả hai đều kẹt, chưa đủ để xếp hạng chúng.

### Sự cố: PPO bị dừng vì hết bộ nhớ

Khoảng 32 phút sau khi bắt đầu, tiến trình PPO bị hệ thống dừng vì Docker hết bộ nhớ (7,8 GB dùng hết, vùng hoán đổi
đầy). Nguyên nhân là lỗi trong `watch-ai.sh`: mỗi 5 phút script khởi động lại bản game có đồ hoạ nhưng lệnh dừng chỉ
tắt tiến trình cha, để lại tiến trình con chiếm khoảng 290 MB mỗi lần. Lúc phát hiện có 15 tiến trình như vậy.

Đã sửa:

- `watch-ai.sh` chạy bản game trong nhóm tiến trình riêng và dừng cả nhóm; đã kiểm tra lại sau một lần đổi mô hình,
  chỉ còn đúng hai tiến trình của bản đang chạy.
- Thêm `cleanup-orphans.sh` để dọn tiến trình và bản game mồ côi.
- PPO được chạy tiếp từ bản lưu ở 143.360 bước.

Hệ quả cần nhớ khi đọc số liệu:

- Từ phút 32 tới phút 73, A2C chạy một mình nên nhanh hơn (trung bình cả lượt 236 bước/giây). So sánh "theo thời
  gian" giữa hai mô hình vì thế không còn công bằng; so sánh "theo số bước" vẫn dùng được.
- Trong lúc dọn dẹp, một lệnh xoá nhầm các file tạm của bản game số 0 thuộc lượt A2C. Lượt này vẫn chạy tiếp không
  báo lỗi vì các file đã được mở sẵn, nhưng nhật ký sự kiện của bản game đó từ thời điểm này không còn được ghi.

### Số liệu cuối của thí nghiệm 1 (dừng lúc 17:02, 13/12/2026)

| | PPO | A2C |
|---|---|---|
| Bước đã học | 627.200 | 2.001.920 |
| Thời gian chạy | 135 phút | 176 phút |
| Phần thưởng TB mỗi ván, đoạn đầu → đoạn cuối | −44,3 → −35,3 | −36,3 → −41,0 |
| Tỉ lệ qua tầng khi huấn luyện, đoạn cuối | 1,1% | 0,9% |
| Tỉ lệ qua tầng trong mọi lượt đánh giá | 0,13% (94 lượt) | 0,16% (390 lượt) |

Thêm 1 triệu bước cho A2C và 480.000 bước cho PPO không đổi kết luận: không thuật toán nào học được cách qua tầng.
Phần thưởng của PPO dao động giữa −34 và −44 qua các đoạn, nên mức −35 ở cuối chưa phải là tiến bộ chắc chắn.

## Thí nghiệm 3: học bắt chước so với PPO từ đầu

Bắt đầu 13/12/2026, 17:10. (Thí nghiệm 2, so sánh hai kiến trúc mạng, chưa chạy.)

### Câu hỏi

Thí nghiệm 1 cho thấy AI gần như không bao giờ tự tìm ra phần thưởng lớn. Nếu cho AI xem một bot viết sẵn chơi và
bắt chước theo, nó có học được việc tìm đường nhanh hơn tự mò không?

### Nhiệm vụ đổi so với thí nghiệm 1

Bot viết sẵn duy nhất trong mã gốc (`FindRandomGoal_Bot`) chỉ biết tìm đường, không biết đánh quái. Vì vậy cả hai
mô hình của thí nghiệm này chơi nhiệm vụ đơn giản hơn: `Diablo-FindRandomGoal-v0`, tầng 1, **không có quái**, mục tiêu
là tìm tới một ô đích được đánh dấu ở vị trí ngẫu nhiên. Đây cũng là bước đầu trong chuỗi huấn luyện của tác giả gốc
(tìm đích → tìm cầu thang → dọn tầng → dọn mọi tầng). Kết quả của thí nghiệm này không so trực tiếp được với thí nghiệm 1.

### Cách làm

| | `exp3-il` (bắt chước) | `exp3-ppo` (đối chứng) |
|---|---|---|
| Cách học | Xem 5.000 ván bot chơi, học chọn đúng nước đi của bot (học có giám sát, giai đoạn 1 của `train-il`) | PPO tự chơi, học từ phần thưởng |
| Mạng | cnn3, 128 chiều, LSTM, chuỗi 32 bước | giống hệt |
| Mỗi lần cập nhật | 8 ván mẫu (khoảng 2.200 bước) | 2.560 bước, 4 lượt |
| Tốc độ học | 0,001 | 0,001 |
| Luồng CPU | 5 | 4 |

Cách đo chung: tỉ lệ ván mà mô hình **tự chơi** tới được đích (32 ván kiểm tra sau mỗi 10 lần cập nhật với mô hình
bắt chước; 8 ván đánh giá với PPO). Với mô hình bắt chước còn có "tỉ lệ giống bot": phần trăm nước đi trùng với bot.

### Dự đoán (ghi trước khi có kết quả)

1. Mô hình bắt chước sẽ đạt tỉ lệ tới đích cao hơn PPO ở cùng thời gian chạy.
2. Tỉ lệ giống bot sẽ tăng nhanh lúc đầu rồi chậm lại; tỉ lệ tới đích sẽ tăng trễ hơn, vì một nước sai giữa ván có
   thể làm hỏng cả ván dù phần lớn nước đi đúng.
3. PPO từ đầu sẽ khá hơn thí nghiệm 1 vì nhiệm vụ không có quái, nhưng vẫn thấp.

### Sửa lỗi mã gốc

Phần học bắt chước của mã gốc không chạy được nguyên trạng. Bốn chỗ đã sửa (có trong `patches/apple-silicon.patch`):

| Chỗ | Lỗi | Sửa |
|---|---|---|
| `diablo-ai.py`, `prepare_directory_for_run` | `demos-il` và `train-il` không khai báo tuỳ chọn `--best-drop` nên báo lỗi thiếu thuộc tính | Dùng `getattr` với giá trị mặc định |
| `rl/imitation.py`, `train` | Lấy trung bình theo trục 0 trên một con số đơn | Bọc bằng `np.atleast_1d` |
| `rl/imitation.py`, `train` | In mảng một phần tử bằng định dạng số thực | Đổi sang số thực trước khi in |
| `rl/imitation.py`, `train` | Ghi mảng numpy vào sổ đăng ký mô hình dạng JSON | Đổi sang số thực |

Lỗi thứ tư làm hỏng file sổ đăng ký `models/.metadata.json` giữa chừng khi ghi. Đã khôi phục từ bản sao tự động
`.metadata.json.bkp` và kiểm tra lại: sổ đọc được, đủ các mô hình cũ.

Chạy thử trước khi chạy thật (32 ván mẫu): bot ghi khoảng 3.600 bước/giây, mỗi ván khoảng 270 bước; huấn luyện bắt
chước đạt khoảng 440 bước/giây và tỉ lệ giống bot tăng từ 37% lên 46% sau 60.000 bước.

### Sự cố khi khởi động: thiếu bộ nhớ lần nữa

Lượt bắt chước bị hệ thống dừng hai lần ngay ở lần cập nhật đầu (với 64 rồi 32 ván mỗi lần cập nhật). Mỗi lần cập
nhật của `train-il` đưa toàn bộ các ván trong lô qua mạng cùng lúc: 32 ván là khoảng 8.600 bước, gấp hơn ba lần lô
2.560 bước của PPO, và phần tính đạo hàm cần vài GB. Lần chạy thử trước đó qua được vì khi ấy không có mô hình nào
khác đang chạy. Đã giảm xuống 8 ván mỗi lần cập nhật (khoảng 2.200 bước, gần bằng lô của PPO) và kiểm tra sau mỗi 10
lần cập nhật. Lượt bắt chước chạy thật từ 17:37; tiến trình chính dùng khoảng 2,2–2,8 GB.

### Số liệu đầu (17:50, sau 13 phút bắt chước và 33 phút PPO)

| | Bắt chước | PPO từ đầu |
|---|---|---|
| Bước đã học | 90.797 | 220.160 |
| Tốc độ | khoảng 120–150 bước/giây | khoảng 125 bước/giây |
| Giống bot trên ván mẫu đang học | 40% → 62% | – |
| Giống bot trên ván kiểm tra chưa từng thấy | 44% → 53% → 55% | – |
| Tự chơi tới đích | 0% (3 lần kiểm tra, 32 ván mỗi lần) | 0% khi huấn luyện và đánh giá |

Chưa mô hình nào tới được đích. Tỉ lệ giống bot tăng đúng như dự đoán 2; còn quá sớm để nói về dự đoán 1 và 3.

### Đính chính cách đo (18:55)

Các con số "tự chơi tới đích 0%" ghi ở trên là **sai cách đo**, không phải kết quả thật. Nhiệm vụ
`Diablo-FindRandomGoal-v0` là bản cũ trong mã gốc và không bao giờ báo cờ "thành công", nên cột thành công luôn bằng 0
dù mô hình có tới đích. Phần thưởng của nhiệm vụ này chỉ có một loại: +20 khi tới đích, 0 trong mọi trường hợp khác
(kiểm tra trong `diablo_env.py`, lớp `DiabloEnv_FindRandomGoal_v0`). Vì vậy tỉ lệ tới đích thật = phần thưởng trung
bình mỗi ván / 20. Trang theo dõi đã được sửa để tính theo cách này.

Hệ quả thứ hai: nhiệm vụ này không có phần thưởng nhỏ dọc đường (khám phá ô mới...) như thí nghiệm 1. PPO từ đầu chỉ
nhận tín hiệu khi tình cờ đi trúng ô đích.

### Kết quả sau 75 phút bắt chước và 95 phút PPO (18:51)

| | Bắt chước | PPO từ đầu |
|---|---|---|
| Bước đã học | 486.951 | 517.120 |
| Giống bot trên ván kiểm tra chưa từng thấy | 44% → 80% | – |
| Tới đích khi tự chơi thử, 10 lần kiểm tra đầu | 1,2% | – |
| Tới đích khi tự chơi thử, 10 lần kiểm tra gần nhất | 6,9% (32 ván mỗi lần) | 0,3% (41 lượt gần nhất, 8 ván mỗi lượt) |
| Tới đích khi huấn luyện (có yếu tố ngẫu nhiên) | – | 1,4% → 3,7% → 1,2% → 1,0% theo bốn phần tư |
| Entropy | 2,0 → 0,68 | 2,38, không đổi |

Từng lần kiểm tra của mô hình bắt chước (giống bot : tới đích):
44%:0, 53%:0, 55%:0, 58%:3%, 61%:0, 62%:0, 66%:0, 66%:0, 69%:3%, 70%:6%, 72%:9%, 71%:6%, 73%:3%, 76%:9%, 75%:6%,
77%:12%, 75%:9%, 76%:3%, 78%:3%, 80%:9%.

### Đối chiếu với dự đoán

| Dự đoán | Kết quả tới giờ |
|---|---|
| 1. Bắt chước tới đích nhiều hơn PPO trong cùng thời gian | Đúng tới giờ: khoảng 7% so với 0,3% khi chơi thử. Mỗi lần kiểm tra chỉ 32 ván nên từng con số dao động mạnh (3% tới 12%) |
| 2. Giống bot tăng trước, tới đích tăng trễ hơn | Đúng: giống bot lên 66% mà tới đích vẫn gần 0; chỉ từ khoảng 70% trở lên mới tới đích đều |
| 3. PPO khá hơn thí nghiệm 1 nhưng vẫn thấp | Không so được: nhiệm vụ và phần thưởng khác hẳn. PPO ở đây không học được gì: entropy đứng yên ở 2,38, tức vẫn chơi gần như ngẫu nhiên; 1–4% tới đích khi huấn luyện là do đi ngẫu nhiên trúng đích |

Nhận xét: giống bot 80% nghe cao nhưng một ván dài khoảng 270 bước, nên vẫn có hàng chục nước sai mỗi ván, và mô hình
chưa được học cách sửa khi đã lệch khỏi đường bot đi. Đây là điểm yếu quen thuộc của học bắt chước thuần.

### Dừng lượt PPO đối chứng (19:00)

`exp3-ppo` dừng ở 558.080 bước sau 1 giờ 44 phút, vẫn chưa học được gì (entropy 2,38). Lượt bắt chước chạy tiếp một
mình và nhanh lên từ khoảng 120 lên khoảng 220–250 bước/giây.

### Hết giai đoạn 1 (21:51)

Giai đoạn 1 tự dừng sau 1.010 lần cập nhật, khoảng 2,32 triệu bước, 4 giờ 13 phút. Trung bình mỗi 10 lần kiểm tra
(32 ván mỗi lần):

| Lần kiểm tra | Tới đích | Giống bot |
|---|---|---|
| 1–10 | 1,2% | 60% |
| 11–20 | 7,2% | 75% |
| 21–30 | 11,9% | 81% |
| 31–40 | 19,1% | 85% |
| 41–50 | 25,9% | 87% |
| 51–60 | 30,0% | 88% |
| 61–70 | 31,9% | 89% |
| 71–80 | 38,8% | 90% |
| 81–90 | 41,2% | 90% |
| 91–100 | 39,4% | 90,5% |

Tới đích khoảng 40% so với 0,3% của PPO từ đầu. Từ lần kiểm tra thứ 70 đường cong gần như đi ngang, nên dừng ở đây
là hợp lý.

Lý do nó tự dừng không phải vì "hết tiến bộ" theo nghĩa thật. Mã gốc dừng khi tỉ lệ thành công không tăng sau 100 lần
kiểm tra, mà cờ thành công của nhiệm vụ này luôn bằng 0, nên bộ đếm kiên nhẫn tăng ở mọi lần kiểm tra. Cũng vì thế mã
gốc không lưu "mô hình tốt nhất"; bản cuối giai đoạn 1 được sao lại thành `status-phase1.pt`.

Lỗi thứ năm của mã gốc: bộ đếm kiên nhẫn lưu chung trong `status.pt` và không đặt lại khi đổi giai đoạn, nên giai đoạn
2 sẽ dừng ngay khi khởi động. Đã sửa trong `patches/apple-silicon.patch`: đổi giai đoạn thì đếm lại từ 0.

### Giai đoạn 2: khởi động bộ chấm điểm (bắt đầu 21:51)

Khái niệm: mô hình có hai đầu ra. Đầu "actor" chọn nước đi; đầu "critic" ước lượng từ tình huống này sẽ thu được bao
nhiêu phần thưởng. Giai đoạn 1 chỉ dạy actor. PPO dùng critic để biết một nước đi tốt hơn hay kém hơn mong đợi; nếu
critic còn ngẫu nhiên thì những lần cập nhật đầu của PPO sẽ đẩy actor đi sai hướng và phá mất phần đã bắt chước được.
Giai đoạn 2 đóng băng toàn bộ mô hình trừ critic, rồi dạy critic đoán phần thưởng trên các ván mẫu.

Lệnh: `view/exp3-phase2.sh` (`--phase2`, tốc độ học 0,01, tổng 4 triệu bước tính cả giai đoạn 1, kiểm tra mỗi 20 lần
cập nhật). Tác giả gốc dùng 0,1 rồi hạ xuống 0,01.

Dự đoán ghi trước:
1. Sai số của critic (`vL`) giảm rõ; tỉ lệ tới đích và độ giống bot không đổi, vì actor bị đóng băng.
2. Nhanh hơn giai đoạn 1 vì chỉ cập nhật một phần nhỏ của mạng.

Những phút đầu: tốc độ khoảng 560 bước/giây (giai đoạn 1 là 240–300); `vL` từ khoảng 70 xuống khoảng 30; giống bot
giữ ở 90%.

### Tạm dừng giai đoạn 2 để tắt máy (22:20)

Dừng ở lần cập nhật 1.260 (2,90 trên 4 triệu bước, sau 25 phút); bản lưu gần nhất ở lần 1.240. Sai số của critic giảm
từ khoảng 70 xuống khoảng 30 trong vài phút đầu rồi gần như đi ngang; độ chính xác của critic từ 4% lên 12–15%. Giống
bot giữ ở 90,5%, tới đích 35% qua 12 lần kiểm tra (actor bị đóng băng nên khác biệt so với 40% là dao động). Hai dự
đoán của giai đoạn 2 đều đúng tới giờ.

Chạy tiếp: bật container `dx`, rồi `docker exec -d dx bash -lc '/view/exp3-phase2.sh'` (lệnh có `--continue`).
Việc còn lại: hết giai đoạn 2, rồi PPO tinh chỉnh trên nhiệm vụ tìm đích, rồi chuyển sang nhiệm vụ có quái.
