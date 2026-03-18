  1: a = 10
  2: b = 5
  3: c = 3
  4: if a > b goto L1
  5: goto L2
  6: L1:
  7: if b > c goto L3
  8: goto L4
  9: L3:
 10: t1 = a + b
 11: t2 = t1 + c
 12: a = t2
 13: goto L5
 14: L4:
 15: t3 = a - c
 16: a = t3
 17: L5:
 18: goto L6
 19: L2:
 20: t4 = b + 1
 21: b = t4
 22: L6:
