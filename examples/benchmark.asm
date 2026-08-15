; Benchmarking by doing 1024-bit addition 256 x 256 times

main:
    MOVI R6, 0xFF

outer_loop:
    CALL inner_loop
    
    JZ exit, R6
    DEC R6
    
    JMP outer_loop

inner_loop:
    PUSH R6

    MOVI R6, 0xFF

    MOVI R0, 127
    SUB SP, SP, R0
    PUSHI 1

    SUB SP, SP, R0
    PUSHI 1

inner_loop_loop:
    MOVI R0, 128
    MOVI R1, 0
    MOVI R2, 128
    MOVI R3, 128

    CALL u_nbyte_add

    JZ inner_loop_exit, R6
    DEC R6

    JMP inner_loop_loop

inner_loop_exit:
    MOVI R0, 128
    ADD SP, SP, R0
    ADD SP, SP, R0

    POP R6
    RET


; ---  memcpy n-bytes relative to FP end  --- ;

; --- n-byte Addition Routine Start --- ;

;; Computes c = a + b, where a, b and c are n-byte integers

;; Arguments
;; R0: n - The number of bytes the arithmetic has to be performed
;; R1: a - Index of lowest byte of "a" relative to FP, assuming that the next byte (if it exists) is at "FP + a + 1" and so on 
;; R2: b - Similar for "b"
;; R3: c - Similar for "c"

u_nbyte_add:
    ;; R0 and R1 used for active addition
    ;; R2 and R3 for carry propogation
    ;; R4, R5 and R6 for accessing the stack
    ;; R7 for n

    ; Since R6 and R7 are callee saved
    PUSH R6
    PUSH R7

    ; Load n
    MOV R7, R0

    ; Load stack offsets
    MOV R4, R1
    MOV R5, R2
    MOV R6, R3

    CLR R2
    CLR R3

u_nbyte_add_loop1:
    JZ u_nbyte_add_exit, R7
    DEC R7

    ; Get the two bytes to add
    LOAD R0, FP, R4
    INC R4

    LOAD R1, FP, R5
    INC R5

    ; Add them and store carry in R3
    ADD R1, R1, R0
    
    MOVI R0, 1
    SHR R3, SR, R0

    ; Add previous carry and catch the new carry in R2
    ADD R1, R1, R2
    SHR R2, SR, R0

    ; Total carry for this byte
    OR R2, R2, R3

    ; Store current byte
    STORE R1, FP, R6
    INC R6

    JMP u_nbyte_add_loop1

u_nbyte_add_exit:
    POP R7
    POP R6
    RET

; ---  n-byte Addition Routine End  --- ;


exit: