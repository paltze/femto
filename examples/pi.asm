; Machin's Formula Pi Calculator
; pi = 16 * atan(1/5) - 4 * atan(1/239)
;
; Computes 21 digits of Pi using 14-byte Base-100 fixed-point arithmetic
; (1 integer byte + 10 output fractional bytes + 3 guard bytes), then packs
; the result into BCD so the hex register dump directly reads Pi:
;
;   R0: 03  R1: 14  R2: 15  R3: 92  R4: 65  R5: 35
;   R6: 89  R7: 79  R8: 32  R9: 38  R10: 46

main:
    ; Allocate 11 bytes on the stack for the BCD-packed digits
    MOVI R0, 11
    SUB SP, SP, R0

    CALL solve

    POP R0
    POP R1
    POP R2
    POP R3
    POP R4
    POP R5
    POP R6
    POP R7
    POP R8
    POP R9
    POP R10

    JMP exit


; --- Solve Routine Start --- ;

solve:
    ; Allocate three 14-byte Base-100 arrays on the stack (42 bytes total):
    ;   SP +  0 .. SP + 13 : term  (LSB at +0,  MSB at +13)
    ;   SP + 14 .. SP + 27 : power (LSB at +14, MSB at +27)
    ;   SP + 28 .. SP + 41 : sum   (LSB at +28, MSB at +41)
    MOVI R0, 42
    SUB SP, SP, R0

    ; Zero all 42 bytes
    PUSHI 2             ; dst = 0 + 2
    PUSHI 42            ; n = 42
    CALL b100_zero
    MOVI R0, 2
    ADD SP, SP, R0


    ; === Term 1: sum += 16 * atan(1/5) === ;

    ; Initialize power = 16
    MOVI R0, 16
    MOVI R1, 27         ; power MSB
    STORE R0, SP, R1

    ; power /= 5  ->  power = 16 / 5
    PUSHI 5             ; d = 5
    PUSHI 30            ; msb_off = 27 + 3
    PUSHI 14            ; n = 14
    CALL b100_div_u8
    MOVI R0, 3
    ADD SP, SP, R0

    ; Loop 20 terms: k = 1, 3, 5, ..., 39
    MOVI R6, 20         ; iteration counter
    MOVI R7, 1          ; k

atan5_loop:
    JZ atan5_done, R6
    DEC R6

    ; term = power
    PUSHI 3             ; dst = term (0 + 3)
    PUSHI 17            ; src = power (14 + 3)
    PUSHI 14            ; n = 14
    CALL smemcpy
    MOVI R0, 3
    ADD SP, SP, R0

    ; term /= k
    PUSH R7             ; d = k
    PUSHI 16            ; msb_off = term MSB (13 + 3)
    PUSHI 14            ; n = 14
    CALL b100_div_u8
    MOVI R0, 3
    ADD SP, SP, R0

    ; If (k & 0b10) == 0 -> sum += term, else -> sum -= term
    MOVI R0, 0b10
    AND R0, R7, R0
    JNZ atan5_sub, R0

    PUSHI 32            ; c = sum (28 + 4)
    PUSHI 4             ; b = term (0 + 4)
    PUSHI 32            ; a = sum (28 + 4)
    PUSHI 14            ; n = 14
    CALL b100_add
    MOVI R0, 4
    ADD SP, SP, R0
    JMP atan5_next

atan5_sub:
    PUSHI 32            ; c = sum (28 + 4)
    PUSHI 4             ; b = term (0 + 4)
    PUSHI 32            ; a = sum (28 + 4)
    PUSHI 14            ; n = 14
    CALL b100_sub
    MOVI R0, 4
    ADD SP, SP, R0

atan5_next:
    ; power /= 25
    PUSHI 25            ; d = 25
    PUSHI 30            ; msb_off = power MSB (27 + 3)
    PUSHI 14            ; n = 14
    CALL b100_div_u8
    MOVI R0, 3
    ADD SP, SP, R0

    INC R7
    INC R7
    JMP atan5_loop

atan5_done:


    ; === Term 2: sum -= 4 * atan(1/239) === ;

    ; Zero power
    PUSHI 16            ; dst = power (14 + 2)
    PUSHI 14            ; n = 14
    CALL b100_zero
    MOVI R0, 2
    ADD SP, SP, R0

    ; Initialize power = 4
    MOVI R0, 4
    MOVI R1, 27         ; power MSB
    STORE R0, SP, R1

    ; power /= 239  ->  power = 4 / 239
    PUSHI 239           ; d = 239
    PUSHI 30            ; msb_off = 27 + 3
    PUSHI 14            ; n = 14
    CALL b100_div_u8
    MOVI R0, 3
    ADD SP, SP, R0

    ; Loop 6 terms: k = 1, 3, 5, 7, 9, 11
    MOVI R6, 6          ; iteration counter
    MOVI R7, 1          ; k

atan239_loop:
    JZ atan239_done, R6
    DEC R6

    ; term = power
    PUSHI 3             ; dst = term (0 + 3)
    PUSHI 17            ; src = power (14 + 3)
    PUSHI 14            ; n = 14
    CALL smemcpy
    MOVI R0, 3
    ADD SP, SP, R0

    ; term /= k
    PUSH R7             ; d = k
    PUSHI 16            ; msb_off = term MSB (13 + 3)
    PUSHI 14            ; n = 14
    CALL b100_div_u8
    MOVI R0, 3
    ADD SP, SP, R0

    ; Negated signs: if (k & 0b10) == 0 -> sum -= term, else -> sum += term
    MOVI R0, 0b10
    AND R0, R7, R0
    JNZ atan239_add, R0

    PUSHI 32            ; c = sum (28 + 4)
    PUSHI 4             ; b = term (0 + 4)
    PUSHI 32            ; a = sum (28 + 4)
    PUSHI 14            ; n = 14
    CALL b100_sub
    MOVI R0, 4
    ADD SP, SP, R0
    JMP atan239_next

atan239_add:
    PUSHI 32            ; c = sum (28 + 4)
    PUSHI 4             ; b = term (0 + 4)
    PUSHI 32            ; a = sum (28 + 4)
    PUSHI 14            ; n = 14
    CALL b100_add
    MOVI R0, 4
    ADD SP, SP, R0

atan239_next:
    ; power /= 239^2 (two consecutive divisions by 239)
    PUSHI 239
    PUSHI 30            ; msb_off = power MSB (27 + 3)
    PUSHI 14
    CALL b100_div_u8
    MOVI R0, 3
    ADD SP, SP, R0

    PUSHI 239
    PUSHI 30            ; msb_off = power MSB (27 + 3)
    PUSHI 14
    CALL b100_div_u8
    MOVI R0, 3
    ADD SP, SP, R0

    INC R7
    INC R7
    JMP atan239_loop

atan239_done:


    ; === Pack top 11 Base-100 bytes of sum into BCD in main's return buffer === ;
    ; FP inside solve points directly to main's 11-byte return buffer.
    MOVI R0, 11
    MOVI R1, 41         ; SP + 41 = sum[13] (integer part '3')
    CLR R2              ; FP + 0  = return slot for R0
    MOVI R7, 1          ; shift constant for SR

solve_copy_loop:
    JZ solve_copy_done, R0
    DEC R0

    LOAD R3, SP, R1     ; R3 = Base-100 byte (0..99)
    CLR R4              ; tens = 0
    MOVI R5, 10

bcd_loop:
    SUB R6, R3, R5      ; R6 = R3 - 10
    SHR R8, SR, R7      ; borrow bit
    JNZ bcd_done, R8    ; if R3 < 10, done
    CLR R3
    ADD R3, R3, R6      ; R3 -= 10
    INC R4              ; tens++
    JMP bcd_loop

bcd_done:
    MOVI R5, 4
    SHL R4, R4, R5      ; tens << 4
    OR R3, R4, R3       ; (tens << 4) | ones

    STORE R3, FP, R2

    DEC R1
    INC R2
    JMP solve_copy_loop

solve_copy_done:
    ; Deallocate local buffers and return
    MOVI R0, 42
    ADD SP, SP, R0
    RET

; --- Solve Routine End --- ;


; --- Zero n-bytes relative to FP Start --- ;
;; FP + 0: n
;; FP + 1: dst

b100_zero:
    LOAD R1, FP, FP     ; n (offset 0)
    MOVI R0, 1
    LOAD R2, FP, R0     ; dst
    CLR R3

b100_zero_loop:
    JZ b100_zero_done, R1
    DEC R1
    STORE R3, FP, R2
    INC R2
    JMP b100_zero_loop

b100_zero_done:
    RET

; --- Zero n-bytes relative to FP End --- ;


; --- memcpy n-bytes relative to FP Start --- ;
;; FP + 0: n
;; FP + 1: src
;; FP + 2: dst

smemcpy:
    LOAD R0, FP, FP     ; n (offset 0)
    MOVI R1, 1
    LOAD R1, FP, R1     ; src
    MOVI R2, 2
    LOAD R2, FP, R2     ; dst

smemcpy_loop:
    JZ smemcpy_done, R0
    DEC R0
    LOAD R3, FP, R1
    STORE R3, FP, R2
    INC R1
    INC R2
    JMP smemcpy_loop

smemcpy_done:
    RET

; --- memcpy n-bytes relative to FP End --- ;


; --- Base-100 n-byte Addition Start --- ;
;; Computes c = a + b (LSB at lowest offset)
;; FP + 0: n
;; FP + 1: a
;; FP + 2: b
;; FP + 3: c

b100_add:
    PUSH R6
    PUSH R7

    LOAD R7, FP, FP     ; n (offset 0)
    MOVI R0, 1
    LOAD R4, FP, R0     ; offset a
    MOVI R0, 2
    LOAD R5, FP, R0     ; offset b
    MOVI R0, 3
    LOAD R6, FP, R0     ; offset c

    CLR R2              ; carry = 0
    MOVI R3, 1          ; shift constant for SR

b100_add_loop:
    JZ b100_add_done, R7
    DEC R7

    LOAD R0, FP, R4
    INC R4
    LOAD R1, FP, R5
    INC R5

    ADD R1, R1, R0      ; a[i] + b[i] (max 198)
    ADD R1, R1, R2      ; + carry     (max 199)

    MOVI R0, 100
    SUB R0, R1, R0      ; R0 = R1 - 100; borrow bit set iff R1 < 100
    SHR R2, SR, R3      ; R2 = 1 if R1 < 100, else 0
    JNZ b100_add_no_carry, R2

    ; R1 >= 100: store R1 - 100 and set carry = 1
    STORE R0, FP, R6
    MOVI R2, 1
    JMP b100_add_next

b100_add_no_carry:
    STORE R1, FP, R6
    CLR R2

b100_add_next:
    INC R6
    JMP b100_add_loop

b100_add_done:
    POP R7
    POP R6
    RET

; --- Base-100 n-byte Addition End --- ;


; --- Base-100 n-byte Subtraction Start --- ;
;; Computes c = a - b (assumes a >= b, LSB at lowest offset)
;; FP + 0: n
;; FP + 1: a
;; FP + 2: b
;; FP + 3: c

b100_sub:
    PUSH R6
    PUSH R7

    LOAD R7, FP, FP     ; n (offset 0)
    MOVI R0, 1
    LOAD R4, FP, R0     ; offset a
    MOVI R0, 2
    LOAD R5, FP, R0     ; offset b
    MOVI R0, 3
    LOAD R6, FP, R0     ; offset c

    CLR R2              ; borrow = 0
    MOVI R3, 1          ; shift constant for SR

b100_sub_loop:
    JZ b100_sub_done, R7
    DEC R7

    LOAD R0, FP, R4
    INC R4
    LOAD R1, FP, R5
    INC R5

    ADD R1, R1, R2      ; b[i] + borrow (0..100)
    SUB R0, R0, R1      ; a[i] - (b[i] + borrow)
    SHR R2, SR, R3      ; R2 = 1 if borrow occurred, else 0
    JZ b100_sub_no_borrow, R2

    ; Wrap negative result mod 256 into Base-100 by adding 100
    MOVI R1, 100
    ADD R0, R0, R1

b100_sub_no_borrow:
    STORE R0, FP, R6
    INC R6
    JMP b100_sub_loop

b100_sub_done:
    POP R7
    POP R6
    RET

; --- Base-100 n-byte Subtraction End --- ;


; --- Base-100 In-Place Division by 8-bit Unsigned Divisor Start --- ;
;; Divides n-byte Base-100 array in-place from MSB down to LSB
;; FP + 0: n
;; FP + 1: msb_off (offset of MSB relative to FP)
;; FP + 2: d       (divisor, 1 <= d <= 239)

b100_div_u8:
    PUSH R6
    PUSH R7
    PUSH R8
    PUSH R9
    PUSH R10

    LOAD R7, FP, FP     ; n (offset 0)
    MOVI R0, 1
    LOAD R6, FP, R0     ; ptr (starts at MSB, decrements to LSB)
    MOVI R0, 2
    LOAD R8, FP, R0     ; divisor d

    MOVI R9, 1          ; shift constant for SR
    CLR R4              ; rem_lo = 0
    CLR R5              ; rem_hi = 0

b100_div_byte_loop:
    JZ b100_div_done, R7
    DEC R7

    ; Compute 16-bit (R5:R4) = rem * 100 + digit[i]
    ; Uses 100 = 4 + 32 + 64 via doubling (max value 23899 < 65535)

    ; x = 2 * rem
    ADD R4, R4, R4
    SHR R0, SR, R9
    ADD R5, R5, R5
    ADD R5, R5, R0

    ; x = 4 * rem
    ADD R4, R4, R4
    SHR R0, SR, R9
    ADD R5, R5, R5
    ADD R5, R5, R0

    ; acc (R3:R2) = 4 * rem
    CLR R2
    ADD R2, R2, R4
    CLR R3
    ADD R3, R3, R5

    ; x = 8 * rem
    ADD R4, R4, R4
    SHR R0, SR, R9
    ADD R5, R5, R5
    ADD R5, R5, R0

    ; x = 16 * rem
    ADD R4, R4, R4
    SHR R0, SR, R9
    ADD R5, R5, R5
    ADD R5, R5, R0

    ; x = 32 * rem
    ADD R4, R4, R4
    SHR R0, SR, R9
    ADD R5, R5, R5
    ADD R5, R5, R0

    ; acc += 32 * rem (now 36 * rem)
    ADD R2, R2, R4
    SHR R0, SR, R9
    ADD R3, R3, R5
    ADD R3, R3, R0

    ; x = 64 * rem
    ADD R4, R4, R4
    SHR R0, SR, R9
    ADD R5, R5, R5
    ADD R5, R5, R0

    ; rem = acc + 64 * rem (now 100 * rem)
    ADD R4, R2, R4
    SHR R0, SR, R9
    ADD R5, R3, R5
    ADD R5, R5, R0

    ; rem += digit[i]
    LOAD R1, FP, R6
    ADD R4, R4, R1
    SHR R0, SR, R9
    ADD R5, R5, R0

    ; Divide R5:R4 by R8 -> quotient in R10 (0..99), remainder stays in R5:R4
    CLR R10

b100_div_sub_loop:
    JNZ b100_div_do_sub, R5     ; If rem_hi != 0, rem >= 256 > d
    SUB R0, R4, R8              ; rem_hi == 0: check rem_lo < d
    SHR R1, SR, R9
    JNZ b100_div_sub_done, R1   ; Done if borrow occurred (rem_lo < d)
    CLR R4
    ADD R4, R4, R0              ; rem_lo = rem_lo - d
    INC R10
    JMP b100_div_sub_loop

b100_div_do_sub:
    SUB R4, R4, R8
    SHR R0, SR, R9
    SUB R5, R5, R0
    INC R10
    JMP b100_div_sub_loop

b100_div_sub_done:
    STORE R10, FP, R6           ; Write quotient digit back in-place
    DEC R6                      ; Advance toward LSB
    JMP b100_div_byte_loop

b100_div_done:
    POP R10
    POP R9
    POP R8
    POP R7
    POP R6
    RET

; --- Base-100 In-Place Division End --- ;

exit:
