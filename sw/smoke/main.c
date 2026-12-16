#include <stdint.h>

#define REG_CYCLE_LO (*(volatile uint32_t *)0x40000000)
#define REG_SIM_CHAR (*(volatile uint32_t *)0x40000008)

static void put_str(const char *s) {
    while (*s) {
        REG_SIM_CHAR = (uint32_t)(unsigned char)(*s++);
    }
}

static void put_hex(uint32_t v) {
    const char *hex = "0123456789ABCDEF";
    put_str("0x");
    for (int i = 28; i >= 0; i -= 4) {
        REG_SIM_CHAR = (uint32_t)hex[(v >> i) & 0xFU];
    }
}

int main(void) {
    volatile int a = 123;
    volatile int b = 456;

    uint32_t t0 = REG_CYCLE_LO;
    int prod = a * b;          // 觸發 libgcc __mulsi3
    int quot = prod / 13;      // 觸發 libgcc __divsi3
    uint32_t t1 = REG_CYCLE_LO;

    put_str("Smoke Test: prod="); put_hex((uint32_t)prod);
    put_str(" quot=");            put_hex((uint32_t)quot);
    put_str(" cycles=");          put_hex(t1 - t0);
    put_str("\n");

    return (prod == 56088 && quot == 4314 && (t1 - t0) != 0) ? 0 : 1;
}
