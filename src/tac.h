#ifndef TAC_H
#define TAC_H

#define MAX_TAC 4096
#define MAX_NAME 64

typedef struct {
    int  line;
    char op[MAX_NAME];     /* =, +, -, *, /, %, ifgt, iflt, ifge, ifle, ifeq, ifne, goto, label, param */
    char arg1[MAX_NAME];
    char arg2[MAX_NAME];
    char result[MAX_NAME];
} TACInstr;

extern TACInstr tac_list[MAX_TAC];
extern int      tac_count;

/* emit helpers */
void tac_emit_assign  (const char *result, const char *arg1);
void tac_emit_binop   (const char *result, const char *arg1, const char *op, const char *arg2);
void tac_emit_ifgoto  (const char *arg1, const char *relop, const char *arg2, const char *label);
void tac_emit_goto    (const char *label);
void tac_emit_label   (const char *label);
void tac_emit_return  (const char *val);   /* val may be "" */

/* name generators */
char *new_temp  (void);   /* t1, t2 ... */
char *new_label (void);   /* L1, L2 ... */

void tac_print  (const char *filename);  /* write numbered TAC to file */
void tac_reset  (void);

#endif
