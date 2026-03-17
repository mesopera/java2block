CC      = gcc
CFLAGS  = -Wall -Wno-unused-function -Wno-implicit-function-declaration
SRCDIR  = src
OUTDIR  = output
BINDIR  = .

TARGET  = java2blocks

# Generated sources
LEX_C   = $(SRCDIR)/lex.yy.c
PAR_C   = $(SRCDIR)/y.tab.c
PAR_H   = $(SRCDIR)/y.tab.h

SRCS    = $(LEX_C) $(PAR_C) $(SRCDIR)/tac.c $(SRCDIR)/blocks.c $(SRCDIR)/dot.c

.PHONY: all clean test

all: $(OUTDIR) $(TARGET)

$(OUTDIR):
	mkdir -p $(OUTDIR)

$(PAR_C) $(PAR_H): $(SRCDIR)/parser.y
	bison -d -o $(PAR_C) $(SRCDIR)/parser.y

$(LEX_C): $(SRCDIR)/lexer.l $(PAR_H)
	flex -o $(LEX_C) $(SRCDIR)/lexer.l

$(TARGET): $(SRCS)
	$(CC) $(CFLAGS) -I$(SRCDIR) $(SRCS) -o $(TARGET) -lfl

# ------------------------------------------------------------------ #
# Tests                                                               #
# ------------------------------------------------------------------ #
TESTS = if_else while for do_while nested_if break_continue logical_ops large

test: all
	@echo ""
	@echo "===== Running test suite ====="
	@passed=0; failed=0; \
	for t in $(TESTS); do \
		printf "  %-20s " "$$t ..."; \
		./$(TARGET) tests/input/$$t.java > /dev/null 2>&1 && \
			{ echo "PASS"; passed=$$((passed+1)); } || \
			{ echo "FAIL"; failed=$$((failed+1)); }; \
	done; \
	echo ""; \
	echo "  Passed: $$passed / $$((passed+failed))"; \
	echo ""

test_syntax_error: all
	@echo "  syntax_error (expect non-zero exit)..."
	@./$(TARGET) tests/input/syntax_error.java > /dev/null 2>&1 && \
		echo "  FAIL (should have errored)" || echo "  PASS (error caught)"

clean:
	rm -f $(LEX_C) $(PAR_C) $(PAR_H)
	rm -f $(TARGET)
	rm -f $(OUTDIR)/*.tac $(OUTDIR)/*.dot $(OUTDIR)/*.png

# Quick single-file run helper
run:
	@echo "Usage: make run FILE=path/to/file.java"
	@test -n "$(FILE)" && ./$(TARGET) $(FILE) || true
