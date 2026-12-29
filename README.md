# SQRT IP – Tính căn bậc hai trên FPGA Arty A7-35T

## 1. Giới thiệu

Dự án thiết kế IP tính căn bậc hai số nguyên không dấu 32 bit bằng VHDL, tích hợp với MicroBlaze thông qua AXI4-Lite trên kit FPGA Arty A7-35T.

Người dùng nhập số từ máy tính qua UART. FPGA thực hiện phép tính bằng thuật toán digit-by-digit và trả về căn bậc hai nguyên (ROOT) cùng phần dư (REM).

## 2. Thông số kỹ thuật

- FPGA: Digilent Arty A7-35T.
- Vivado/Vitis 2025.1.
- Clock: 100 MHz.
- Đầu vào: số nguyên không dấu 32 bit.
- Đầu ra: ROOT 16 bit, REM 17 bit.
- Giao tiếp: AXI4-Lite và UART (9600 baud).

## 3. Chức năng các file chính

| File | Chức năng |
|---|---|
| `isqrt32_core.vhd` | Tính căn bậc hai và phần dư bằng 16 vòng lặp. |
| `sqrt_ip.vhd` | Khối top-level của Custom IP. |
| `sqrt_ip_slave_lite_v1_0_S00_AXI.vhd` | Giao tiếp AXI4-Lite, điều khiển IP và truyền dữ liệu. |
| `tb_sqrt_ip.vhd` | Mô phỏng và kiểm tra kết quả IP. |
| `software/sqrt.c` | Chương trình C chạy trên MicroBlaze, nhận số qua UART và hiển thị kết quả. |
| `design_sprt_ip_wrapper.xsa` | File mô tả phần cứng phục vụ tạo platform trên Vitis. |

## 4. Luồng hoạt động

```mermaid
flowchart LR
    A["Máy tính / UART"] <--> B["MicroBlaze"]
    B <-->|AXI4-Lite| C["SQRT IP"]
    C <--> D["Lõi tính căn bậc hai"]
```

## 5. Hướng dẫn sử dụng

### Vivado

1. Mở `sqrt_ip.xpr` bằng Vivado 2025.1.
2. Kiểm tra IP Repository trỏ tới thư mục `ip_repo`.
3. Mở Block Design, Validate Design và Generate Output Products.
4. Chạy Synthesis, Implementation và Generate Bitstream.
5. Export Hardware kèm bitstream để tạo XSA nếu đã sửa phần cứng.

Để chạy mô phỏng, mở `ip_repo/edit_sqrt_ip_v1_0.xpr`, chọn testbench `tb_sqrt_ip` làm simulation top và chạy Behavioral Simulation.

### Vitis

1. Tạo Platform Component từ `design_sprt_ip_wrapper.xsa` (hoặc XSA mới).
2. Chọn MicroBlaze, standalone domain; cấu hình stdin/stdout là `axi_uartlite_0`.
3. Tạo Application Component và thêm `software/sqrt.c`. Chỉ giữ một file chứa hàm `main()`.
4. Build, nạp bitstream và chạy chương trình trên kit qua JTAG.
5. Mở Serial Terminal, chọn cổng COM, baud rate 9600, 8N1, flow control OFF, local echo ON.
6. Nhập số nguyên từ 0 đến 4294967295 và nhấn Enter.

## 6. Ví dụ sử dụng

Với đầu vào 200, kết quả mong đợi là:

```text
Nhap DIN: 200
ROOT = 14
REM  = 4
```

Ta có: 200 = 14² + 4.

Log XSim trong project gốc ghi nhận cả 6 ca kiểm thử đều PASS.
