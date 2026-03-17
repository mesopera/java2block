#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "tac.h"

TACInstr tac_list[MAX_TAC];
int      tac_count = 0;

static int temp_count  = 0;
static int label_count = 0;

static char temp_buf [MAX_NAME];
static char label_buf[MAX_NAME];

char *new_temp(void)  { snprintf(temp_buf,  MAX_NAME, "t%d", ++temp_count);  return temp_buf;  }
char *new_label(void) { snprintf(label_buf, MAX_NAME, "L%d", ++label_count); return label_buf; }

void tac_reset(void) {
    tac_count   = 0;
    temp_count  = 0;
    label_count = 0;
}

static TACInstr *next_instr(void) {
    if (tac_count >= MAX_TAC) { fprintf(stderr, "TAC overflow\n"); exit(1); }
    TACInstr *i = &tac_list[tac_count++];
    memset(i, 0, sizeof(*i));
    i->line = tac_count;
    return i;
}

void tac_emit_assign(const char *result, const char *arg1) {
    TACInstr *i = next_instr();
    strncpy(i->op,     "=",    MAX_NAME-1);
    strncpy(i->arg1,   arg1,   MAX_NAME-1);
    strncpy(i->result, result, MAX_NAME-1);
}

void tac_emit_binop(const char *result, const char *arg1, const char *op, const char *arg2) {
    TACInstr *i = next_instr();
    strncpy(i->op,     op,     MAX_NAME-1);
    strncpy(i->arg1,   arg1,   MAX_NAME-1);
    strncpy(i->arg2,   arg2,   MAX_NAME-1);
    strncpy(i->result, result, MAX_NAME-1);
}

void tac_emit_ifgoto(const char *arg1, const char *relop, const char *arg2, const char *label) {
    TACInstr *i = next_instr();
    strncpy(i->op,     relop, MAX_NAME-1);
    strncpy(i->arg1,   arg1,  MAX_NAME-1);
    strncpy(i->arg2,   arg2,  MAX_NAME-1);
    strncpy(i->result, label, MAX_NAME-1);
}

void tac_emit_goto(const char *label) {
    TACInstr *i = next_instr();
    strncpy(i->op,   "goto",  MAX_NAME-1);
    strncpy(i->arg1, label,   MAX_NAME-1);
}

void tac_emit_label(const char *label) {
    TACInstr *i = next_instr();
    strncpy(i->op,   "label", MAX_NAME-1);
    strncpy(i->arg1, label,   MAX_NAME-1);
}

void tac_emit_return(const char *val) {
    TACInstr *i = next_instr();
    strncpy(i->op,   "return", MAX_NAME-1);
    if (val) strncpy(i->arg1, val, MAX_NAME-1);
}

/* pretty-print one instruction */
static void print_instr(FILE *f, const TACInstr *i) {
    fprintf(f, "%3d: ", i->line);
    if      (strcmp(i->op, "label")  == 0) fprintf(f, "%s:",           i->arg1);
    else if (strcmp(i->op, "goto")   == 0) fprintf(f, "goto %s",       i->arg1);
    else if (strcmp(i->op, "return") == 0) {
        if (i->arg1[0]) fprintf(f, "return %s", i->arg1);
        else            fprintf(f, "return");
    }
    else if (strcmp(i->op, "=")      == 0) fprintf(f, "%s = %s",       i->result, i->arg1);
    else if (strcmp(i->op, ">")==0 || strcmp(i->op,"<")==0 ||
             strcmp(i->op,">=")==0 || strcmp(i->op,"<=")==0 ||
             strcmp(i->op,"==")==0 || strcmp(i->op,"!=")==0)
        fprintf(f, "if %s %s %s goto %s", i->arg1, i->op, i->arg2, i->result);
    else
        fprintf(f, "%s = %s %s %s",       i->result, i->arg1, i->op, i->arg2);
    fprintf(f, "\n");
}

void tac_print(const char *filename) {
    FILE *f = fopen(filename, "w");
    if (!f) { perror(filename); return; }
    for (int k = 0; k < tac_count; k++) print_instr(f, &tac_list[k]);
    fclose(f);
    /* also print to stdout */
    printf("\n--- Three-Address Code ---\n");
    for (int k = 0; k < tac_count; k++) print_instr(stdout, &tac_list[k]);
}
