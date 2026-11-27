#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>

#define u16 uint16_t
#define u8 uint8_t

#define lo(x) ( (u8) ( (x) & (0xFF) ) )
#define hi(x) ( (u8) ( ((x) >> 8) & (0xFF) ) )
#define comb(hi, lo) ( (((u16)(hi)) << 8) | ((u16)(lo)) )

#define ZERO_FLAG 0x01
#define CARRY_FLAG 0x02

#define fetch_macro                             \
    instr = comb(mem[pc + 1], mem[pc]);         \
    opcode = instr >> 12;                       \
    r1 = (instr >> 8) & 0xF;                    \
    r2 = (instr >> 4) & 0xF;                    \
    r3 = instr & 0xF;                           \
    imm = instr & 0xFF;                         \
    pc += 2;

int load_from_hex(const char* path, u8 *mem) {
    FILE* fp = fopen(path, "r");

    char line[8];
    u16 n = 0;

    while(fgets(line, sizeof(line), fp)) {
        u16 instr;
        sscanf(line, "%hx", &instr);

        mem[n++] = lo(instr);
        mem[n++] = hi(instr);
    }

    fclose(fp);

    return n;
}

void dump_registers(u8 *r, u16 sp, u16 pc) {
    for (int i = 0; i <= 15; i++)
        printf("R%d: %02hX\n", i, r[i]);

    printf("SP: %02hX\n", sp);
    printf("PC: %02hX\n", pc);
}

void dump_memory(u8 *mem) {
    int count = 0;

    for (int i = 0xF001; i <= 0xF400; i++) {
        printf("%02hX ", mem[i]);

        count = (count + 1) % 32;
        if (!count)
            printf("\n");
    }
}

int main(int argc, char* argv[]) {
    if (argc <= 1) {
        printf("Please pass a hex file to execute\n");
        return 0;
    }

    u8 r[16] = {0}, mem[65536] = {0};
    u16 sp = 0xF000, fp = 0xF000, pc = 0;

    int end = load_from_hex(argv[1], mem);

    static void *dispatch[] = {
        &&ADD, &&SUB, &&AND, &&OR,
        &&XOR, &&NOT, &&SHL, &&SHR,
        &&MOVI,
        &&LOAD,
        &&STORE,
        &&JMP,
        &&JZ,
        &&JNZ,
        &&CALL,
        &&RET
    };

    u16 instr;
    u8 opcode, r1, r2, r3, imm;

    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];

ADD:
    if (r1 == 14 && r2 == 14) {
        sp += r[r3];
        if (pc >= end) goto done;
        fetch_macro
        goto *dispatch[opcode];
    }

    r[13] = 0;

    if ((u16)r[r2] + (u16)r[r3] > 255)
        r[13] |= CARRY_FLAG;

    r[r1] = r[r2] + r[r3];

    if (r[r1] == 0)
        r[13] |= ZERO_FLAG;

    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];

SUB:
    if (r1 == 14 && r2 == 14) {
        sp -= r[r3];
        if (pc >= end) goto done;
        fetch_macro
        goto *dispatch[opcode];
    }

    r[13] = 0;

    if (r[r2] < r[r3])
        r[13] |= CARRY_FLAG;

    r[r1] = r[r2] - r[r3];

    if (r[r1] == 0)
        r[13] |= ZERO_FLAG;

    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];

AND:
    r[r1] = r[r2] & r[r3];
    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];

OR:
    r[r1] = r[r2] | r[r3];
    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];

XOR:
    r[r1] = r[r2] ^ r[r3];
    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];

NOT:
    r[r1] = ~r[r2];
    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];

SHL:
    r[r1] = r[r2] << r[r3];
    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];

SHR:
    r[r1] = r[r2] >> r[r3];
    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];

MOVI:
    r[r1] = imm;
    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];

LOAD: {
    u16 addr;

    if (r2 == 14)
        addr = sp + r[r3];
    else if (r2 == 11)
        addr = fp + r[r3];
    else
        addr = comb(r[r2], r[r3]);

    r[r1] = mem[addr];
    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];
}

STORE: {
    u16 addr;

    if (r2 == 14)
        addr = sp + r[r3];
    else if (r2 == 11)
        addr = fp + r[r3];
    else
        addr = comb(r[r2], r[r3]);

    mem[addr] = r[r1];
    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];
}

JMP:
    pc = comb(r[r1], r[r2]);
    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];

JZ:
    if (r[r3] == 0)
        pc = comb(r[r1], r[r2]);
    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];

JNZ:
    if (r[r3] != 0)
        pc = comb(r[r1], r[r2]);
    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];

CALL: {
    u16 label = comb(r[r1], r[r2]);

    sp -= 4;

    mem[sp]     = hi(pc);
    mem[sp + 1] = lo(pc);
    mem[sp + 2] = hi(fp);
    mem[sp + 3] = lo(fp);

    fp = sp + 4;
    pc = label;
    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];
}

RET: {
    if (fp != sp + 4) {
        printf("Improper stack handling detected\n");
        exit(0);
    }

    pc = comb(mem[sp], mem[sp + 1]);
    fp = comb(mem[sp + 2], mem[sp + 3]);
    sp += 4;
    if (pc >= end) goto done;
    fetch_macro
    goto *dispatch[opcode];
}

done:
    dump_registers(r, sp, pc);
    dump_memory(mem);

    return 0;
}
