/*
 * sqrt_ip - Arty A7 / MicroBlaze / Vitis standalone
 * Hardware: design_sprt_ip_wrapper.xsa (Vivado 2025.1).
 * BSP stdin and stdout: axi_uartlite_0 at 0x40600000.
 * Terminal: 9600 baud, 8N1, flow control off, local echo ON.
 * The baud rate is configured in Vivado, not in this program.
 * Use this as the only application source defining main().
 * The square root is calculated by hardware, not by this C program.
 */
#include "xparameters.h"
#include "xil_types.h"
#include "xil_io.h"
#include "xil_printf.h"

/* Terminal Local Echo ON: leave this at 0.
 * Terminal Local Echo OFF: change this to 1 to echo from MicroBlaze. */
#ifndef UART_ECHO
#define UART_ECHO 0
#endif

/* Address from the MicroBlaze data map in design_1.hwh.
 * Some BSPs do not export a macro for a custom IP. */
#define XSA_SQRT_BASE 0xC0000000U
#ifndef SQRT_BASE
#if defined(XPAR_SQRT_IP_0_BASEADDR)
#define SQRT_BASE XPAR_SQRT_IP_0_BASEADDR
#elif defined(XPAR_SQRT_IP_0_S00_AXI_BASEADDR)
#define SQRT_BASE XPAR_SQRT_IP_0_S00_AXI_BASEADDR
#else
#define SQRT_BASE XSA_SQRT_BASE
#endif
#endif

#if SQRT_BASE != XSA_SQRT_BASE
#error "SQRT address differs from design_sprt_ip_wrapper.xsa. Check the platform."
#endif

#define REG_CTRL       0x00U
#define REG_STATUS     0x04U
#define REG_DIN        0x08U
#define REG_ROOT       0x0CU
#define REG_REM        0x10U
#define REG_ID         0x14U

#define START_MASK     0x01U
#define BUSY_MASK      0x01U
#define DONE_MASK      0x02U
#define IP_ID          0x49535154U
#define TIMEOUT        1000000U

extern char inbyte(void);

/* Print all unsigned 32-bit values even with a minimal xil_printf. */
static void print_u32(u32 value)
{
    char buf[11];
    unsigned int i = sizeof(buf) - 1U;

    buf[i] = '\0';
    do {
        buf[--i] = (char)('0' + value % 10U);
        value /= 10U;
    } while (value != 0U);

    xil_printf("%s", &buf[i]);
}

/* Return a nonzero value if the requested status is not observed. */
static int wait_status(u32 mask, u32 expected)
{
    u32 i;
    for (i = 0U; i < TIMEOUT; ++i) {
        if ((Xil_In32(SQRT_BASE + REG_STATUS) & mask) == expected)
            return 0;
    }
    return -1;
}

/* Calculate integer square root through the custom hardware IP. */
static int sqrt_hw(u32 din, u32 *root, u32 *remainder)
{
    if (wait_status(BUSY_MASK, 0U) != 0)
        return -1;

    /* Clear stale DONE (write-one-to-clear). */
    Xil_Out32(SQRT_BASE + REG_STATUS, DONE_MASK);

    /* Load DIN and send START. */
    Xil_Out32(SQRT_BASE + REG_DIN, din);
    Xil_Out32(SQRT_BASE + REG_CTRL, START_MASK);

    /* The hardware handles all 16 digit-by-digit iterations. */
    if (wait_status(DONE_MASK, DONE_MASK) != 0)
        return -2;

    *root = Xil_In32(SQRT_BASE + REG_ROOT);
    *remainder = Xil_In32(SQRT_BASE + REG_REM);
    return 0;
}

/* Read one decimal unsigned 32-bit number over the BSP's stdin UART.
 * Empty lines (including the LF in CRLF) are ignored.
 * Non-digit characters and overflow are rejected.
 */
static int read_u32(u32 *result)
{
    char line[32];
    unsigned int len = 0U, extra = 0U, i;
    u32 value = 0U;

    for (;;) {
        char c = inbyte();

        if (c == '\r' || c == '\n') {
            if (len == 0U && extra == 0U)
                continue;
            xil_printf("\r\n");
            break;
        }

        /* Accept both Backspace and DEL from serial terminals. */
        if (c == '\b' || c == 0x7F) {
            if (extra != 0U)
                --extra;
            else if (len != 0U)
                --len;
            else
                continue;
#if UART_ECHO
            xil_printf("\b \b");
#endif
            continue;
        }

        if (len < sizeof(line))
            line[len++] = c;
        else
            ++extra;
#if UART_ECHO
        xil_printf("%c", (c >= ' ' && c <= '~') ? c : '?');
#endif
    }

    if (extra != 0U)
        return -1;

    for (i = 0U; i < len; ++i) {
        u32 digit;
        if (line[i] < '0' || line[i] > '9')
            return -1;
        digit = (u32)(line[i] - '0');
        if (value > (0xFFFFFFFFU - digit) / 10U)
            return -1;
        value = value * 10U + digit;
    }

    *result = value;
    return 0;
}

static void show_timeout(int rc)
{
    if (rc == -1)
        xil_printf("TIMEOUT: BUSY stayed high.\r\n");
    else
        xil_printf("TIMEOUT: DONE not set after START.\r\n");
}

int main(void)
{
    u32 din, root, rem;
    int rc;

    /* Check the IP identity without starting any calculation. */
    if (Xil_In32(SQRT_BASE + REG_ID) != IP_ID) {
        xil_printf("IP ID ERROR. Check bitstream and address.\r\n");
        return 1;
    }

    for (;;) {
        xil_printf("Nhap DIN: ");
        if (read_u32(&din) != 0) {
            xil_printf("Nhap so nguyen tu 0 den 4294967295.\r\n");
            continue;
        }

        rc = sqrt_hw(din, &root, &rem);
        if (rc != 0) {
            show_timeout(rc);
            continue;
        }

        xil_printf("ROOT = ");
        print_u32(root);
        xil_printf("\r\nREM  = ");
        print_u32(rem);
        xil_printf("\r\n\r\n");
    }
}
