int i = 0;
int sum = 0;
while (i < 10) {
    if (i == 5) {
        break;
    }
    if (i == 3) {
        i = i + 1;
        continue;
    }
    sum = sum + i;
    i = i + 1;
}
