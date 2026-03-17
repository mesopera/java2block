int a = 1;
int b = 2;
int c = 3;
int d = 4;
int e = 5;
int result = 0;
int i = 0;
int j = 0;
int temp = 0;

while (i < 10) {
    j = 0;
    while (j < 10) {
        if (i > j) {
            temp = i - j;
        } else {
            temp = j - i;
        }
        if (temp < 3) {
            result = result + temp;
        }
        j = j + 1;
    }
    i = i + 1;
}

for (int k = 0; k < 5; k++) {
    if (k == 2) {
        continue;
    }
    result = result + k;
}

int x = a + b;
int y = c + d;
int z = x + y + e;

if (z > 10 && result < 100) {
    z = z + 1;
} else {
    z = z - 1;
}

if (a > 0 || b > 0) {
    result = result + 1;
}

do {
    a = a + 1;
} while (a < 5);

i = 0;
while (i < 20) {
    if (i == 10) {
        break;
    }
    i = i + 1;
}

result = result + z + a;
