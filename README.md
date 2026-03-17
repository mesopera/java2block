# java2blocks — Java to Basic Block Diagram Generator

Converts a subset of Java code into Three-Address Code (TAC) and a
visual control-flow diagram (PNG/SVG) using FLEX, Bison, and Graphviz.

---

## Dependencies

Install on Ubuntu/Debian:

    sudo apt-get install flex bison gcc graphviz

macOS (Homebrew):

    brew install flex bison gcc graphviz

Windows: use WSL then run the Ubuntu commands above.

---

## Build

    make

This runs flex, bison, and gcc and produces the `java2blocks` binary.

---

## Run

    ./java2blocks tests/input/if_else.java

Outputs three files into `output/`:

    output/if_else.tac     Three-address code with line numbers
    output/if_else.dot     Graphviz DOT source
    output/if_else.png     Visual control-flow diagram

---

## Run all tests

    make test

Runs all 8 test inputs and reports PASS/FAIL for each.

To test error handling (expects non-zero exit):

    make test_syntax_error

---

## Supported Java Subset

    int x = 5;
    x = x + 1;
    if (x > 0) { ... } else { ... }
    while (x < 10) { ... }
    for (int i = 0; i < n; i++) { ... }
    do { ... } while (x < 5);
    break;
    continue;
    return x;

Operators: + - * / %  >  <  >=  <=  ==  !=  &&  ||

NOT supported: functions, classes, arrays, strings, switch-case,
               float/boolean types, System.out.println.

---

## TAC Format

Each instruction is printed as:

     1: x = 10
     2: y = 5
     3: if x > y goto L1
     4: goto L2
     5: L1:
     6: t1 = x + 1
     7: x = t1
     8: goto L3
     9: L2:
    10: t2 = y + 1
    11: y = t2
    12: L3:
    13: t3 = x + y
    14: z = t3

---

## Diagram

Blocks are rectangles containing their TAC instructions.
- Entry block: blue fill
- Exit block:  red fill, double border
- Conditional edges: green = True, red = False
- Unconditional edges: grey

---

## Clean

    make clean

Removes generated C files, binary, and output files.

---

## File Structure

    java2blocks/
    ├── src/
    │   ├── lexer.l       FLEX lexer
    │   ├── parser.y      Bison parser + TAC emission + main()
    │   ├── tac.h / tac.c TAC instruction list + emit functions
    │   ├── blocks.h / blocks.c  Leader detection + partitioning + edge tracking
    │   └── dot.h / dot.c DOT file generation + Graphviz rendering
    ├── tests/
    │   ├── input/        Java test files
    │   └── expected/     Golden TAC output files
    ├── output/           Generated at runtime (gitignored)
    ├── Makefile
    └── README.md
