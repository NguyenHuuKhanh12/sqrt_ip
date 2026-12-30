# SQRT IP – Tính căn bậc hai trên FPGA Arty A7-35T

## 1. Giới thiệu

Dự án thiết kế IP tính căn bậc hai nguyên của số không dấu 32 bit bằng VHDL. IP được tích hợp với MicroBlaze qua giao tiếp AXI4-Lite trên kit FPGA Arty A7-35T.

Người dùng nhập số từ máy tính qua UART. MicroBlaze chuyển dữ liệu đến IP, đọc kết quả và gửi về máy tính. Lõi tính toán sử dụng thuật toán digit-by-digit để xác định căn nguyên (`ROOT`) và phần dư (`REM`).

## 2. Thông số kỹ thuật

- FPGA: Digilent Arty A7-35T.
- Công cụ: Vivado và Vitis 2025.1.
- Tần số xung nhịp: 100 MHz.
- Đầu vào: số nguyên không dấu 32 bit.
- Đầu ra: `ROOT` 16 bit, `REM` 17 bit.
- Thời gian tính toán của lõi: 16 chu kỳ, tương ứng 160 ns ở 100 MHz.
- Giao tiếp: AXI4-Lite và UART (9600 baud).

## 3. Chức năng các file chính

| File | Chức năng |
|---|---|
| [isqrt32_core.vhd](ip_repo/sqrt_ip_1_0/hdl/isqrt32_core.vhd) | Tính căn nguyên và phần dư qua 16 bước, mỗi bước xử lý hai bit đầu vào. |
| [sqrt_ip.vhd](ip_repo/sqrt_ip_1_0/hdl/sqrt_ip.vhd) | Khối cấp cao nhất của IP, kết nối giao tiếp AXI4-Lite với phần xử lý. |
| [sqrt_ip_slave_lite_v1_0_S00_AXI.vhd](ip_repo/sqrt_ip_1_0/hdl/sqrt_ip_slave_lite_v1_0_S00_AXI.vhd) | Giải mã địa chỉ, xử lý đọc/ghi thanh ghi và điều khiển lõi tính căn. |
| [tb_sqrt_ip.vhd](ip_repo/edit_sqrt_ip_v1_0.sim/tb_sqrt_ip.vhd) | Mô phỏng giao dịch AXI4-Lite và kiểm tra cả căn nguyên lẫn phần dư. |
| [Chương trình C trong software/](software/) | Chạy trên MicroBlaze, nhận số qua UART, điều khiển IP và hiển thị kết quả. |
| [design_sprt_ip_wrapper.xsa](design_sprt_ip_wrapper.xsa) | Chứa mô tả phần cứng và bitstream để tạo nền tảng trên Vitis. |

## 4. Luồng hoạt động

```mermaid
flowchart LR
    A["Máy tính"] <-->|UART| B["MicroBlaze"]
    B <-->|AXI4-Lite| C["Thanh ghi SQRT IP"]
    C <--> D["Lõi tính căn bậc hai"]
```

## 5. Bản đồ thanh ghi AXI4-Lite

Trong thiết kế này, địa chỉ cơ sở của `sqrt_ip_0` là `0xC0000000`. IP có 8 thanh ghi rộng 32 bit, mỗi thanh ghi chiếm 4 byte. Các bit địa chỉ `A[4:2]` chọn thanh ghi cần truy cập.

| Thanh ghi | Offset | Địa chỉ | Truy cập | Chức năng |
|---|---|---|---|---|
| `CTRL` | `0x00` | `0xC0000000` | Ghi lệnh | Ghi `1` vào bit 0 (`START`) để bắt đầu khi lõi rảnh. Lệnh gửi lúc lõi bận bị bỏ qua. |
| `STATUS` | `0x04` | `0xC0000004` | Đọc / W1C | Bit 0 (`BUSY`) bằng 1 khi IP bận. Bit 1 (`DONE`) bằng 1 khi có kết quả. Ghi `0x02` để xóa `DONE`. |
| `DIN` | `0x08` | `0xC0000008` | Đọc/ghi | Chứa số nguyên không dấu 32 bit cần tính căn. |
| `ROOT` | `0x0C` | `0xC000000C` | Chỉ đọc | Các bit `[15:0]` chứa căn nguyên. |
| `REM` | `0x10` | `0xC0000010` | Chỉ đọc | Các bit `[16:0]` chứa phần dư, bằng `DIN − ROOT²`. |
| `ID` | `0x14` | `0xC0000014` | Chỉ đọc | Chứa mã nhận dạng cố định `0x49535154`. |
| `slv_reg6` | `0x18` | `0xC0000018` | Đọc/ghi | Dự phòng, chưa dùng trong phép tính. |
| `slv_reg7` | `0x1C` | `0xC000001C` | Đọc/ghi | Dự phòng, chưa dùng trong phép tính. |

**W1C** (Write One to Clear) nghĩa là ghi 1 vào bit cần xóa. Đọc `STATUS` không làm mất cờ `DONE`.

### Trình tự điều khiển IP

Khi khởi động, MicroBlaze đọc `ID` và kiểm tra giá trị `0x49535154`. Với mỗi số nhập hợp lệ, chương trình thực hiện các bước sau.

1. Đọc `STATUS` cho đến khi `BUSY = 0`.
2. Ghi `0x02` vào `STATUS` để xóa cờ `DONE` của lần tính trước.
3. Ghi số cần tính căn vào `DIN`.
4. Ghi `0x01` vào `CTRL` để phát lệnh `START`.
5. Đọc `STATUS` cho đến khi `DONE = 1`.
6. Đọc `ROOT` và `REM`, sau đó gửi kết quả về máy tính qua UART.

## 6. Hướng dẫn sử dụng

### Vivado

Nếu dùng tệp XSA có sẵn, có thể chuyển thẳng đến phần **Vitis**. Để tạo lại phần cứng, thực hiện các bước sau.

1. Mở [sqrt_ip.xpr](sqrt_ip.xpr) bằng Vivado 2025.1.
2. Kiểm tra IP Repository trỏ tới thư mục `ip_repo`.
3. Mở Block Design, chạy **Validate Design** và **Generate Output Products**.
4. Chạy **Synthesis**, **Implementation** và **Generate Bitstream**.
5. Chọn **Export Hardware** và bật **Include bitstream** để tạo tệp XSA mới.

Để mô phỏng riêng IP, mở [ip_repo/edit_sqrt_ip_v1_0.xpr](ip_repo/edit_sqrt_ip_v1_0.xpr), đặt `tb_sqrt_ip` làm **Simulation Top**, chạy **Run Behavioral Simulation** rồi chọn **Run All**. Khi cả 6 ca kiểm thử đều đạt, testbench sẽ in `ALL TESTS PASSED`.

### Vitis

1. Kết nối kit với máy tính qua USB-JTAG/UART.
2. Tạo **Platform Component** từ `design_sprt_ip_wrapper.xsa` hoặc tệp XSA vừa xuất.
3. Chọn `microblaze_0`, miền `standalone` và cấu hình `stdin`, `stdout` là `axi_uartlite_0`. Build nền tảng.
4. Tạo **Application Component** và thêm tệp C trong [software/](software/). Chỉ giữ một tệp chứa hàm `main()`.
5. Build ứng dụng, mở Serial Terminal và chọn cổng COM của kit. Đặt **9600 baud, 8N1, Flow Control OFF, Local Echo ON**.
6. Nạp bitstream và chạy ứng dụng qua JTAG. Khi thấy `Nhap DIN:`, nhập một số từ `0` đến `4294967295` rồi nhấn **Enter**.

## 7. Ví dụ sử dụng

Với đầu vào `200`, terminal hiển thị kết quả sau.

```text
Nhap DIN: 200
ROOT = 14
REM  = 4
```

Vì `14² ≤ 200 < 15²`, căn nguyên là `14` và phần dư là `200 − 14² = 4`.
