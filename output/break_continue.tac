  1: i = 0
  2: sum = 0
  3: L1:
  4: if i < 10 goto L3
  5: goto L2
  6: L3:
  7: if i == 5 goto L4
  8: goto L5
  9: L4:
 10: goto L2
 11: L5:
 12: if i == 3 goto L6
 13: goto L7
 14: L6:
 15: t1 = i + 1
 16: i = t1
 17: goto L1
 18: L7:
 19: t2 = sum + i
 20: sum = t2
 21: t3 = i + 1
 22: i = t3
 23: goto L1
 24: L2:
