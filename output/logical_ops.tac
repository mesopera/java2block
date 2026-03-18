  1: x = 5
  2: y = 10
  3: z = 3
  4: if x > 0 goto L1
  5: goto L2
  6: L1:
  7: if y < 20 goto __
  8: goto __
  9: L4:
 10: L3:
 11: t1 = x + 1
 12: x = t1
 13: L4:
 14: if x > 10 goto __
 15: goto L5
 16: L5:
 17: if z < 5 goto L6
 18: goto L7
 19: L6:
 20: t2 = y - 1
 21: y = t2
 22: L7:
