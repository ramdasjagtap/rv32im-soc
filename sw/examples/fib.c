#include "runtime.h"

int main(void){
	int a = 0;
	int b = 1;
	int temp = 0;
	for(int i = 0; i < 15; i++) {
		print_int(a);
		put_char(' ');
		temp = a;
		a = b;
		b = temp + b;
	}
	print("\n");
	print_int(b);
	return 0;
}
