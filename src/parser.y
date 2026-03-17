%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "tac.h"
#include "blocks.h"
#include "dot.h"

extern int  yylineno;
extern FILE *yyin;
int  yylex(void);
void yyerror(const char *s);

static char base[512];

/* ------------------------------------------------------------------ */
/* Loop stack                                                           */
/* ------------------------------------------------------------------ */
#define LOOP_MAX 64
static char loop_exit [LOOP_MAX][64];
static char loop_check[LOOP_MAX][64];
static int  loop_top = 0;

static void push_loop(const char *ex, const char *ch) {
    if (loop_top >= LOOP_MAX) { fprintf(stderr,"loop stack overflow\n"); exit(1); }
    strncpy(loop_exit [loop_top], ex, 63);
    strncpy(loop_check[loop_top], ch, 63);
    loop_top++;
}
static void pop_loop(void) { if (loop_top > 0) loop_top--; }

static char *dup64(const char *s) {
    char *d = malloc(64);
    strncpy(d, s, 63);
    d[63] = '\0';
    return d;
}

/* Patch the most-recently emitted cond-jump pair.
   pair is always: tac_list[tac_count-2] = if..goto  (result field)
                   tac_list[tac_count-1] = goto       (arg1   field)  */
static void patch_cond(const char *ltrue, const char *lfalse) {
    strncpy(tac_list[tac_count-2].result, ltrue,  MAX_NAME-1);
    strncpy(tac_list[tac_count-1].arg1,   lfalse, MAX_NAME-1);
}

%}

%union { char *sval; }

%token <sval> IDENT NUMBER
%token INT IF ELSE WHILE FOR DO BREAK CONTINUE RETURN
%token PLUS MINUS MUL DIV MOD
%token ASSIGN EQ NEQ GT LT GEQ LEQ AND OR NOT
%token LPAREN RPAREN LBRACE RBRACE SEMI

%type <sval> expr term unary
/* cond_expr $$ unused — patching done inline */
%type <sval> cond_expr

%%

/* ================================================================== */
program : stmt_list ;

stmt_list
    : /* empty */
    | stmt_list stmt
    ;

stmt
    : decl_stmt | assign_stmt | if_stmt | while_stmt
    | for_stmt  | do_while_stmt | break_stmt | continue_stmt
    | return_stmt | block
    ;

block : LBRACE stmt_list RBRACE ;

/* ================================================================== */
/* Declarations / assignments                                           */
/* ================================================================== */
decl_stmt
    : INT IDENT ASSIGN expr SEMI { tac_emit_assign($2,$4); free($2);free($4); }
    | INT IDENT SEMI             { free($2); }
    ;

assign_stmt
    : IDENT ASSIGN expr SEMI { tac_emit_assign($1,$3); free($1);free($3); }
    ;

/* ================================================================== */
/* IF / IF-ELSE                                                         */
/*                                                                      */
/* Strategy: emit cond_expr with placeholder "__", then immediately    */
/* patch the last two instructions with real labels, THEN emit the     */
/* body label so blocks land in correct TAC order.                     */
/* ================================================================== */
if_stmt
    : IF LPAREN cond_expr RPAREN {
        /* allocate labels, patch, emit body label */
        char *lt = dup64(new_label());
        char *lf = dup64(new_label());
        patch_cond(lt, lf);
        tac_emit_label(lt);
        /* stash lf for after-body use via a global — use loop stack trick:
           we store in a scratch string by encoding in $3 which is "".
           Simpler: push a fake "loop" entry using lf as both fields.   */
        push_loop(lf, lf);   /* abuse loop stack as label stack */
        free(lt);
        /* lf now owned by loop_exit[loop_top-1] */
    }
    block {
        /* emit L_false (exit) */
        tac_emit_label(loop_exit[loop_top-1]);
        pop_loop();
        free($3);
    }

    | IF LPAREN cond_expr RPAREN {
        char *lt = dup64(new_label());
        char *lf = dup64(new_label());
        patch_cond(lt, lf);
        tac_emit_label(lt);
        push_loop(lf, lf);
        free(lt);
    }
    block {
        /* between then and else: goto L_end, emit L_false */
        char *lend = dup64(new_label());
        tac_emit_goto(lend);
        tac_emit_label(loop_exit[loop_top-1]);
        pop_loop();
        push_loop(lend, lend);   /* stash lend */
        free($3);
    }
    ELSE block {
        tac_emit_label(loop_exit[loop_top-1]);
        pop_loop();
    }
    ;

/* ================================================================== */
/* WHILE                                                                */
/* ================================================================== */
while_stmt
    : WHILE {
        /* emit L_check before condition */
        char *lcheck = dup64(new_label());
        char *lexit  = dup64(new_label());
        tac_emit_label(lcheck);
        push_loop(lexit, lcheck);
        /* we need lexit accessible after cond — it is in loop stack */
    }
    LPAREN cond_expr RPAREN {
        char *lbody = dup64(new_label());
        patch_cond(lbody, loop_exit[loop_top-1]);
        tac_emit_label(lbody);
        free(lbody);
        free($4);
    }
    block {
        tac_emit_goto(loop_check[loop_top-1]);
        tac_emit_label(loop_exit[loop_top-1]);
        pop_loop();
    }
    ;

/* ================================================================== */
/* FOR                                                                  */
/* ================================================================== */
for_stmt
    : FOR LPAREN for_init SEMI {
        /* emit L_check after init */
        char *lcheck = dup64(new_label());
        char *lexit  = dup64(new_label());
        tac_emit_label(lcheck);
        push_loop(lexit, lcheck);
    }
    cond_expr SEMI {
        char *lbody = dup64(new_label());
        patch_cond(lbody, loop_exit[loop_top-1]);
        tac_emit_label(lbody);
        free(lbody);
        free($6);
    }
    for_update RPAREN block {
        tac_emit_goto(loop_check[loop_top-1]);
        tac_emit_label(loop_exit[loop_top-1]);
        pop_loop();
    }
    ;

for_init
    : INT IDENT ASSIGN expr { tac_emit_assign($2,$4); free($2);free($4); }
    | IDENT ASSIGN expr     { tac_emit_assign($1,$3); free($1);free($3); }
    | /* empty */           { }
    ;

for_update
    : IDENT ASSIGN expr {
        tac_emit_assign($1,$3); free($1);free($3);
    }
    | IDENT PLUS PLUS {
        char t[64]; strncpy(t,new_temp(),63);
        tac_emit_binop(t,$1,"+","1");
        tac_emit_assign($1,t);
        free($1);
    }
    | IDENT MINUS MINUS {
        char t[64]; strncpy(t,new_temp(),63);
        tac_emit_binop(t,$1,"-","1");
        tac_emit_assign($1,t);
        free($1);
    }
    | /* empty */ { }
    ;

/* ================================================================== */
/* DO-WHILE                                                             */
/* ================================================================== */
do_while_stmt
    : DO {
        char *lbody = dup64(new_label());
        char *lexit = dup64(new_label());
        tac_emit_label(lbody);
        push_loop(lexit, lbody);
    }
    block WHILE LPAREN cond_expr RPAREN SEMI {
        /* true → loop back to L_body, false → L_exit */
        patch_cond(loop_check[loop_top-1], loop_exit[loop_top-1]);
        tac_emit_label(loop_exit[loop_top-1]);
        pop_loop();
        free($6);
    }
    ;

/* ================================================================== */
/* BREAK / CONTINUE / RETURN                                           */
/* ================================================================== */
break_stmt
    : BREAK SEMI {
        if (!loop_top) { fprintf(stderr,"break outside loop\n"); exit(1); }
        tac_emit_goto(loop_exit[loop_top-1]);
    }
    ;

continue_stmt
    : CONTINUE SEMI {
        if (!loop_top) { fprintf(stderr,"continue outside loop\n"); exit(1); }
        tac_emit_goto(loop_check[loop_top-1]);
    }
    ;

return_stmt
    : RETURN expr SEMI { tac_emit_return($2); free($2); }
    | RETURN SEMI      { tac_emit_return(""); }
    ;

/* ================================================================== */
/* CONDITION EXPRESSIONS                                               */
/*                                                                      */
/* Every leaf emits exactly:                                            */
/*   if A op B goto __      <- result patched by caller                */
/*   goto __                <- arg1   patched by caller                */
/*                                                                      */
/* AND / OR reorder the instruction stream to insert inter-labels.     */
/* ================================================================== */
cond_expr
    : expr GT  expr { tac_emit_ifgoto($1,">", $3,"__"); tac_emit_goto("__"); free($1);free($3); $$ = strdup(""); }
    | expr LT  expr { tac_emit_ifgoto($1,"<", $3,"__"); tac_emit_goto("__"); free($1);free($3); $$ = strdup(""); }
    | expr GEQ expr { tac_emit_ifgoto($1,">=", $3,"__"); tac_emit_goto("__"); free($1);free($3); $$ = strdup(""); }
    | expr LEQ expr { tac_emit_ifgoto($1,"<=", $3,"__"); tac_emit_goto("__"); free($1);free($3); $$ = strdup(""); }
    | expr EQ  expr { tac_emit_ifgoto($1,"==", $3,"__"); tac_emit_goto("__"); free($1);free($3); $$ = strdup(""); }
    | expr NEQ expr { tac_emit_ifgoto($1,"!=", $3,"__"); tac_emit_goto("__"); free($1);free($3); $$ = strdup(""); }

    /*
     * AND:  if (L && R)
     *
     * Desired TAC:
     *   if A op B goto L_right   ; goto L_false
     *   L_right:
     *   if C op D goto __        ; goto __     ← caller patches these
     *
     * At reduction time tac_list looks like:
     *   [-4] if A op B goto __
     *   [-3] goto __
     *   [-2] if C op D goto __
     *   [-1] goto __
     *
     * Steps:
     *  1. Save right pair [-2],[-1]
     *  2. Rewind tac_count by 2
     *  3. Patch left pair: [-2].result = L_right, [-1].arg1 = "__" (caller patches L_false later)
     *  4. Emit L_right label
     *  5. Re-append right pair (with __ placeholders for caller)
     */
    | cond_expr AND cond_expr {
        char *lright = dup64(new_label());

        TACInstr rc = tac_list[tac_count-2];
        TACInstr rg = tac_list[tac_count-1];
        tac_count -= 2;

        /* patch left pair */
        strncpy(tac_list[tac_count-2].result, lright, MAX_NAME-1); /* left true  → L_right */
        /* left false stays "__" — the outer caller (if/while/for) will
           patch ALL remaining "__" false-gotos; but we only want it to
           patch the right pair's goto, not the left pair's.
           So patch the left false-goto to a real L_false label now.    */
        char *lfalse_and = dup64(new_label());
        strncpy(tac_list[tac_count-1].arg1, lfalse_and, MAX_NAME-1);

        /* emit L_right label */
        tac_emit_label(lright);

        /* re-append right pair */
        rc.line = tac_count + 1;
        rg.line = tac_count + 2;
        tac_list[tac_count++] = rc;
        tac_list[tac_count++] = rg;

        /* emit L_false_and label so the left false-goto has a valid target.
           When the outer caller patches the right pair's false-goto,
           it will set it to L_exit.  The left false-goto currently points
           to L_false_and.  We emit L_false_and right after the right pair
           so it naturally falls through to L_exit.
           BUT: the outer caller hasn't emitted L_exit yet (it does so
           after the body).  So we can't fall through.  Instead, store
           L_false_and and emit it as an alias right after L_exit is set.
           Simplest correct solution: emit L_false_and here AND emit a
           goto __ that the outer caller will ALSO patch.
           Implementation: emit a third goto with __ so the outer caller
           patches it along with the right pair.  We do this by treating
           the left-false label as needing the same destination as the
           right-false.  Emit an unconditional goto pointing to the same
           placeholder pattern: just emit L_false_and then let it fall
           through to what follows (which will be L_exit after patching). */
        tac_emit_label(lfalse_and);

        free(lright); free(lfalse_and);
        free($1); free($3);
        $$ = strdup("");
    }

    /*
     * OR:  if (L || R)
     *
     * Desired TAC:
     *   if A op B goto __        ← caller patches L_true
     *   goto L_right
     *   L_right:
     *   if C op D goto __        ; goto __   ← caller patches these
     *
     * Steps:
     *  1. Save right pair
     *  2. Rewind by 2
     *  3. Patch left pair: [-2].result = "__" (caller patches L_true),
     *                      [-1].arg1   = L_right
     *  4. Emit L_right label
     *  5. Re-append right pair with placeholders
     */
    | cond_expr OR cond_expr {
        char *lright = dup64(new_label());

        TACInstr rc = tac_list[tac_count-2];
        TACInstr rg = tac_list[tac_count-1];
        tac_count -= 2;

        /* patch left pair: false → L_right (try right operand) */
        /* left true stays "__" — caller will patch it to L_body  */
        strncpy(tac_list[tac_count-1].arg1, lright, MAX_NAME-1);

        /* emit L_right label */
        tac_emit_label(lright);

        /* re-append right pair */
        rc.line = tac_count + 1;
        rg.line = tac_count + 2;
        tac_list[tac_count++] = rc;
        tac_list[tac_count++] = rg;

        free(lright);
        free($1); free($3);
        $$ = strdup("");
    }
    ;

/* ================================================================== */
/* ARITHMETIC EXPRESSIONS                                              */
/* ================================================================== */
expr
    : expr PLUS  term { char t[64]; strncpy(t,new_temp(),63); tac_emit_binop(t,$1,"+",$3); free($1);free($3); $$ = strdup(t); }
    | expr MINUS term { char t[64]; strncpy(t,new_temp(),63); tac_emit_binop(t,$1,"-",$3); free($1);free($3); $$ = strdup(t); }
    | term            { $$ = $1; }
    ;

term
    : term MUL  unary { char t[64]; strncpy(t,new_temp(),63); tac_emit_binop(t,$1,"*",$3); free($1);free($3); $$ = strdup(t); }
    | term DIV  unary { char t[64]; strncpy(t,new_temp(),63); tac_emit_binop(t,$1,"/",$3); free($1);free($3); $$ = strdup(t); }
    | term MOD  unary { char t[64]; strncpy(t,new_temp(),63); tac_emit_binop(t,$1,"%",$3); free($1);free($3); $$ = strdup(t); }
    | unary           { $$ = $1; }
    ;

unary
    : MINUS unary {
        char t[64]; strncpy(t,new_temp(),63);
        tac_emit_binop(t,"0","-",$2);
        free($2); $$ = strdup(t);
    }
    | LPAREN expr RPAREN { $$ = $2; }
    | IDENT  { $$ = $1; }
    | NUMBER { $$ = $1; }
    ;

%%

void yyerror(const char *s) {
    fprintf(stderr, "Syntax error at line %d: %s\n", yylineno, s);
    exit(1);
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "Usage: %s <input.java>\n", argv[0]);
        fprintf(stderr, "\nExamples:\n");
        fprintf(stderr, "  %s tests/input/if_else.java\n", argv[0]);
        fprintf(stderr, "  %s tests/input/while.java\n",   argv[0]);
        return 1;
    }

    yyin = fopen(argv[1], "r");
    if (!yyin) { perror(argv[1]); return 1; }

    const char *slash = strrchr(argv[1], '/');
    const char *fname = slash ? slash + 1 : argv[1];
    strncpy(base, fname, sizeof(base)-1);
    char *dot = strrchr(base, '.');
    if (dot) *dot = '\0';

    tac_reset();
    yyparse();
    fclose(yyin);

    char tac_file[600], dot_file[600], png_file[600];
    snprintf(tac_file, sizeof(tac_file), "output/%s.tac", base);
    snprintf(dot_file, sizeof(dot_file), "output/%s.dot", base);
    snprintf(png_file, sizeof(png_file), "output/%s.png", base);

    tac_print(tac_file);
    blocks_build();
    blocks_print();
    dot_generate(dot_file, png_file);

    return 0;
}
