int a = 10;
int b = 5;
int c = 3;
if (a > b) {
    if (b > c) {
        a = a + b + c;
    } else {
        a = a - c;
    }
} else {
    b = b + 1;
}
