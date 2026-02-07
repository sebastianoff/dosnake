org 100h ; com file start

        mov ax, 0013h
        int 10h
        mov ax, 0A000h
        mov es, ax

        xor di, di
        xor ax, ax
        mov cx, 32000
        rep stosw

        call drawborder
        call initfood

update:
        ; when snakelen is incremented the new tail segment snakex[snakelen-1]
        ; would contain the initial value of 20,12, so for a frame you will see
        ; a bllock of snake
        ; to prevent that in case the snake is growing the position must be saved, and
        ; then when eating the food just use that saved position
        movzx bx, [snakelen]
        dec bx
        mov dl, [snakex + bx]
        mov dh, [snakey + bx]

        ; erase tail
        ; since drawblock uses dx dl/dh must be preserved, orelse
        ; instead of having a block of snake drawn for a frame at 20,12
        ; it would be draw for a frame in the corner
        push dx
        mov bl, dl
        mov bh, dh
        xor al, al
        call drawblock
        pop dx

        ; shift body
        movzx cx, [snakelen]
        dec cx
        jz .skipshift
.shift: mov bx, cx
        mov al, [snakex + bx - 1]
        mov [snakex + bx], al
        mov al, [snakey + bx - 1]
        mov [snakey + bx], al
        loop .shift
.skipshift:

        mov ah, 01h
        int 16h
        jz .move

        xor ax, ax
        int 16h
        cmp ah, 48h             ; up
        je .up
        cmp ah, 50h             ; down
        je .down
        cmp ah, 4Bh             ; left
        je .left
        cmp ah, 4Dh             ; right
        je .right
        cmp ah, 01h             ; ESC
        je quit
        jmp .move

.up:    cmp byte [dir], 2       ; can't go up if going down
        je .move
        mov byte [dir], 0
        jmp .move
.down:  cmp byte [dir], 0       ; can't go down if going up
        je .move
        mov byte [dir], 2
        jmp .move
.left:  cmp byte [dir], 1       ; can't go left if going right
        je .move
        mov byte [dir], 3
        jmp .move
.right: cmp byte [dir], 3       ; can't go right if going left
        je .move
        mov byte [dir], 1

.move:
        cmp byte [dir], 0
        je .goup
        cmp byte [dir], 1
        je .goright
        cmp byte [dir], 2
        je .godown
        dec byte [snakex]       ; left
        jmp .draw
.goup:  dec byte [snakey]
        jmp .draw
.godown: inc byte [snakey]
        jmp .draw
.goright: inc byte [snakex]

.draw:
        ; so snake does not eat the border:
        cmp byte [snakex], 0
        je quit
        cmp byte [snakex], 37
        jge quit
        cmp byte [snakey], 0
        je quit
        cmp byte [snakey], 22
        jge quit

        ; check self collision
        mov al, [snakex]        ; head x
        mov ah, [snakey]        ; head y
        movzx cx, [snakelen]
        dec cx                  ; don't check head against itself
        jz .noself              ; skip if snake length is 1
        mov bx, 1               ; start at segment 1
.selfcheck:
        cmp al, [snakex + bx]
        jne .nextself
        cmp ah, [snakey + bx]
        je quit                 ; collision! game over
.nextself:
        inc bx
        loop .selfcheck
.noself:
        
        mov al, [snakex]
        cmp al, [foodx]
        jne .nofood
        mov al, [snakey]
        cmp al, [foody]
        jne .nofood

        ; load the saved snake block
        movzx bx, [snakelen]
        mov [snakex + bx], dl
        mov [snakey + bx], dh
        inc byte [snakelen]
        add word [score], 1
        call initfood
.nofood:

        movzx cx, [snakelen]
        xor bx, bx
.drawbody:
        push cx
        push bx
        mov al, [snakex + bx]
        mov ah, [snakey + bx]
        mov bl, al
        mov bh, ah
        mov al, 10
        call drawblock
        pop bx
        pop cx
        inc bx
        loop .drawbody

        mov bl, [foodx]
        mov bh, [foody]
        mov al, 12 
        call drawblock

        call drawscore

        ; it is important to do all drawing before 0040h is set
        ; for timer so it does not crash

        ; by default it is pretty damn fast so
        ; slow it down a bit to make it playable
        push es
        mov ax, 0040h
        mov es, ax
        mov bx, [es:006Ch]
        add bx, 3

.wait:  cmp [es:006Ch], bx
        jl .wait
        pop es

        jmp update

quit:
        mov ax, 0003h
        int 10h
        mov ax, 4C00h
        int 21h

initfood:
        push es
        mov ax, 0040h
        mov es, ax
        ; timer is the seeder
        mov ax, [es:006Ch]
        pop es

        ; x = (timer % 35) + 1
        xor dx, dx
        mov bx, 35
        div bx
        inc dl
        mov [foodx], dl

        ; y = (timer / 35 % 20) + 1
        xor dx, dx
        mov bx, 20
        div bx
        inc dl
        mov [foody], dl
        ret

; BL=x, BH=y, AL=color
drawblock:
        push ax
        movzx di, bh
        shl di, 3
        add di, 9
        imul di, 320
        movzx ax, bl
        shl ax, 3
        add ax, 9
        add di, ax
        pop ax

        mov dx, 8
.row:   push di
        mov cx, 8
        rep stosb
        pop di
        add di, 320
        dec dx
        jnz .row
        ret

drawscore:
        pusha

        mov ah, 02h
        mov bh, 0
        ; row
        mov dh, 0
        ; column
        mov dl, 1
        int 10h

        mov si, scoretext
.text:  lodsb
        test al, al
        jz .number
        mov ah, 0Eh
        mov bl, 15
        int 10h
        jmp .text

.number:
        mov ax, [score]

        mov bx, 10
        xor cx, cx
.divide:
        xor dx, dx
        ; ax = ax/10, with dx being the remainder
        div bx
        push dx
        inc cx
        test ax, ax
        jnz .divide

.print: pop ax
        add al, '0'
        mov ah, 0Eh
        mov bl, 15
        int 10h
        loop .print

        popa
        ret
drawborder:
        ; top line
        mov di, 8 * 320 + 8
        mov cx, 304
        mov al, 15 ; white
        rep stosb

        ; bottom line
        mov di, 191 * 320 + 8
        mov cx, 304
        rep stosb

        ; sides
        mov di, 8 * 320 + 8
        mov cx, 184
.sides:
        mov byte [es:di], 15 ; left pixel
        mov byte [es:di + 303], 15 ; right pixel
        add di, 320 ; next row
        loop .sides
        ret

snakex times 64 db 20
snakey times 64 db 12
snakelen db 3
foodx db 10
foody db 10
; 0 = up
; 1 = right
; 2 = down
; 3 = left
dir db 1

score dw 0
scoretext db "SCORE:", 0
