  1: a = 1
  2: b = 2
  3: c = 3
  4: d = 4
  5: e = 5
  6: result = 0
  7: i = 0
  8: j = 0
  9: temp = 0
 10: L1:
 11: if i < 10 goto L3
 12: goto L2
 13: L3:
 14: j = 0
 15: L4:
 16: if j < 10 goto L6
 17: goto L5
 18: L6:
 19: if i > j goto L7
 20: goto L8
 21: L7:
 22: t1 = i - j
 23: temp = t1
 24: goto L9
 25: L8:
 26: t2 = j - i
 27: temp = t2
 28: L9:
 29: if temp < 3 goto L10
 30: goto L11
 31: L10:
 32: t3 = result + temp
 33: result = t3
 34: L11:
 35: t4 = j + 1
 36: j = t4
 37: goto L4
 38: L5:
 39: t5 = i + 1
 40: i = t5
 41: goto L1
 42: L2:
 43: k = 0
 44: L12:
 45: if k < 5 goto L14
 46: goto L13
 47: L14:
 48: t6 = k + 1
 49: k = t6
 50: if k == 2 goto L15
 51: goto L16
 52: L15:
 53: goto L12
 54: L16:
 55: t7 = result + k
 56: result = t7
 57: goto L12
 58: L13:
 59: t8 = a + b
 60: x = t8
 61: t9 = c + d
 62: y = t9
 63: t10 = x + y
 64: t11 = t10 + e
 65: z = t11
 66: if z > 10 goto L17
 67: goto L18
 68: L17:
 69: if result < 100 goto __
 70: goto __
 71: L20:
 72: L19:
 73: t12 = z + 1
 74: z = t12
 75: goto L21
 76: L20:
 77: t13 = z - 1
 78: z = t13
 79: L21:
 80: if a > 0 goto __
 81: goto L22
 82: L22:
 83: if b > 0 goto L23
 84: goto L24
 85: L23:
 86: t14 = result + 1
 87: result = t14
 88: L24:
 89: L25:
 90: t15 = a + 1
 91: a = t15
 92: if a < 5 goto L25
 93: goto L26
 94: L26:
 95: i = 0
 96: L27:
 97: if i < 20 goto L29
 98: goto L28
 99: L29:
100: if i == 10 goto L30
101: goto L31
102: L30:
103: goto L28
104: L31:
105: t16 = i + 1
106: i = t16
107: goto L27
108: L28:
109: t17 = result + z
110: t18 = t17 + a
111: result = t18
