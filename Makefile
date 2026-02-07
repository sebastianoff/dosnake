snake.com: snake.asm
	nasm -f bin $< -o $@
	@echo "$$(stat -c%s $@)B"
run: snake.com
	dosbox -c "mount c ." -c "c:" -c "snake.com"
