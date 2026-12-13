# diablo1-rl

Học reinforcement learning (RL) bằng cách cho AI tự chơi **Diablo 1** trên máy Mac chip Apple.

Dự án này không chứa mã nguồn game hay thuật toán huấn luyện. Nó là lớp cài đặt và theo dõi dựng quanh
[rouming/DevilutionX-AI](https://github.com/rouming/DevilutionX-AI), một môi trường Gymnasium cho Diablo 1
chạy trên engine mã nguồn mở [DevilutionX](https://github.com/diasurgical/DevilutionX).

Diablo 1 được chọn vì nó chơi đơn và offline hoàn toàn: không có người chơi khác, không có nền kinh tế chung,
nên cho AI chơi không vi phạm điều khoản nào và không ảnh hưởng tới ai.

## Có gì ở đây

| Đường dẫn | Nội dung |
|---|---|
| `ALGORITHM.md` | Mô tả thuật toán đang dùng: PPO, mạng nơ-ron, phần thưởng, siêu tham số |
| `JOURNAL.md` | Nhật ký: việc đã làm, số đo, tiến độ huấn luyện và quan sát |
| `setup.sh` | Tải mã nguồn gốc, vá, dựng image Docker, khởi động container và bắt đầu huấn luyện |
| `docker/Dockerfile.arm64` | Bản Linux arm64 chỉ dùng CPU (bản gốc cần GPU NVIDIA) |
| `docker/Dockerfile.view` | Thêm màn hình ảo và noVNC để xem đồ hoạ game trên trình duyệt |
| `patches/apple-silicon.patch` | Sửa `ai/futex.py` để chạy trên chip ARM (mã gốc chỉ hỗ trợ x86-64) và năm lỗi nhỏ trong phần học bắt chước của mã gốc |
| `view/exp3-imitation.sh` | Thí nghiệm 3: học bắt chước so với PPO từ đầu |
| `view/exp3-phase2.sh` | Thí nghiệm 3, giai đoạn 2: khởi động bộ chấm điểm (critic) của mô hình bắt chước |
| `view/index.html`, `view/server.py` | Trang theo dõi: màn hình game bên trái, bảng và biểu đồ so sánh các mô hình bên phải |
| `view/common.sh` | Hàm dùng chung: bật màn hình ảo, trang theo dõi, và chạy một lượt huấn luyện |
| `view/start-all.sh` | Huấn luyện một mô hình, kèm bản game có đồ hoạ và trang theo dõi |
| `view/exp1-ppo-vs-a2c.sh` | Thí nghiệm 1: huấn luyện PPO và A2C song song để so sánh |
| `view/summary.py` | In bảng tóm tắt nhật ký huấn luyện của các mô hình |
| `view/cleanup-orphans.sh` | Dọn tiến trình và bản game còn sót khi tiến trình cha đã dừng |
| `view/watch-ai.sh` | Cho mô hình được chọn chơi trên màn hình, 5 phút nạp lại bản lưu mới một lần |

## Cách chạy

Cần Docker Desktop và git trên Mac chip Apple.

```bash
./setup.sh
```

Sau đó mở <http://localhost:6006>. Màn hình game hiện ra sau khi mô hình lưu bản đầu tiên (khoảng một phút).

- Dừng: `docker stop dx`
- Chạy tiếp từ bản đã lưu: `docker start dx && docker exec dx /view/start-all.sh live1 1 16`
- Chạy thí nghiệm PPO so với A2C: `docker exec dx /view/exp1-ppo-vs-a2c.sh`
- Chỉ xem màn hình game: <http://localhost:6080/vnc.html?autoconnect=1&resize=scale>

`setup.sh` ghi lại các bước đã chạy tay trong lần cài đầu tiên; bản thân script chưa được chạy thử trọn vẹn từ đầu.

## Cách hoạt động

- Engine DevilutionX ghi trạng thái game (bản đồ, quái, chỉ số nhân vật) vào một vùng bộ nhớ chia sẻ; phía Python
  đọc vùng đó và gửi phím điều khiển ngược lại. Cơ chế này chỉ có trên Linux, nên mọi thứ chạy trong container.
- Huấn luyện dùng PPO với nhiều bản game chạy ngầm song song. Một bản game riêng chạy có đồ hoạ trên màn hình ảo
  (Xvfb) và được phát ra trình duyệt qua noVNC.
- Trang theo dõi đọc `log.csv` của mô hình đang huấn luyện và nhật ký của ván đang hiển thị.

## Giới hạn đã biết

- **Chậm.** Docker trên Mac không dùng được GPU, nên mạng nơ-ron tính bằng CPU. Trên M4 16 GB, tốc độ đo được
  khoảng 70–125 bước/giây, tức dưới 10 triệu bước mỗi ngày. Game không phải chỗ nghẽn (khoảng 1.100 bước/giây).
- **Học từ con số không sẽ rất lâu.** Tác giả gốc phải cho AI học bắt chước một bot (150 triệu bước) trước khi
  chuyển sang RL.
- **Bản shareware chỉ có 4 tầng đầu.** `spawn.mpq` được tải tự động. Muốn đủ 16 tầng cần mua Diablo và chép
  `DIABDAT.MPQ` vào thư mục `build/` trong container.
- **Ổ exFAT.** macOS tạo các file `._*` làm `docker build` lỗi; `setup.sh` dựng từ một bản sao sạch để tránh.

## Giấy phép

Các file trong repo này là của tác giả repo. DevilutionX-AI dùng Sustainable Use License (chỉ cho dùng cá nhân và
phi thương mại); `patches/apple-silicon.patch` là bản sửa đổi của mã đó và chịu cùng giấy phép. Diablo là tài sản
của Blizzard Entertainment; repo này không chứa dữ liệu game.
