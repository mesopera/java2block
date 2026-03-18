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
/* Generic label stack (used by if/else to pass labels between rules)  */
/* ------------------------------------------------------------------ */
#define LSTACK_MAX 128
static char lstack[LSTACK_MAX][64];
static int  lstack_top = 0;

static void lpush(const char *l) {
    if (lstack_top >= LSTACK_MAX) { fprintf(stderr,"label stack overflow\n"); exit(1); }
    strncpy(lstack[lstack_top++], l, 63);
}
static const char *lpeek(int offset) { /* 0=top, 1=one below top */
    return lstack[lstack_top - 1 - offset];
}
static void lpop(void) { if (lstack_top > 0) lstack_top--; }

/* ------------------------------------------------------------------ */
/* Loop stack (break / continue only)                                  */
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

/* ------------------------------------------------------------------ */
/* Helpers                                                              */
/* ------------------------------------------------------------------ */
static char *dup64(const char *s) {
    char *d = malloc(64);
    strncpy(d, s, 63);
    d[63] = '\0';
    return d;
}

/* Patch the most-recently emitted cond-jump pair:
     tac_list[tac_count-2] = if..goto  (result = true-label)
     tac_list[tac_count-1] = goto       (arg1   = false-label) */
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

%type <sval> expr term unary cond_expr

/* Resolve dangling-else: shift ELSE rather than reducing */
%nonassoc LOWER_THAN_ELSE
%nonassoc ELSE

%%

/* ================================================================== */
program : stmt_list ;

stmt_list
    : /* empty */
    | stmt_list stmt
    ;

stmt
    : decl_stmt
    | assign_stmt
    | if_stmt
    | while_stmt
    | for_stmt
    | do_while_stmt
    | break_stmt
    | continue_stmt
    | return_stmt
    | block
    ;

block : LBRACE stmt_list RBRACE ;

/* ================================================================== */
/* Declarations / assignments                                           */
/* ================================================================== */
decl_stmt
    : INT IDENT ASSIGN expr SEMI { tac_emit_assign($2,$4); free($2); free($4); }
    | INT IDENT SEMI             { free($2); }
    ;

assign_stmt
    : IDENT ASSIGN expr SEMI { tac_emit_assign($1,$3); free($1); free($3); }
    ;

/* ================================================================== */
/* IF / IF-ELSE                                                         */
/*                                                                      */
/* TAC layout (if-only):                                               */
/*   if A op B goto L_true                                             */
/*   goto L_false                                                       */
/*   L_true:  <then-body>                                              */
/*   L_false:                                                           */
/*                                                                      */
/* TAC layout (if-else):                                               */
/*   if A op B goto L_true                                             */
/*   goto L_false                                                       */
/*   L_true:  <then-body>                                              */
/*   goto L_end                                                         */
/*   L_false: <else-body>                                              */
/*   L_end:                                                             */
/*                                                                      */
/* Mid-rule actions emit cond, patch labels, push onto lstack.        */
/* ================================================================== */

if_head
    : IF LPAREN cond_expr RPAREN {
        char *lt = dup64(new_label());   /* L_true  */
        char *lf = dup64(new_label());   /* L_false */
        patch_cond(lt, lf);
        tac_emit_label(lt);
        lpush(lf);                       /* stash L_false for after body */
        free(lt);
        free($3);
    }
    ;

if_stmt
    : if_head block %prec LOWER_THAN_ELSE {
        /* if-only: emit L_false right after body */
        tac_emit_label(lpeek(0));
        lpop();
    }
    | if_head block {
        /* between then and else: goto L_end, emit L_false */
        char *lend = dup64(new_label());
        tac_emit_goto(lend);
        tac_emit_label(lpeek(0));   /* L_false */
        lpop();
        lpush(lend);                /* stash L_end for after else body */
        free(lend);
    }
    ELSE block {
        tac_emit_label(lpeek(0));   /* L_end */
        lpop();
    }
    ;

/* ================================================================== */
/* WHILE                                                                */
/*                                                                      */
/* TAC layout:                                                          */
/*   L_check:                                                           */
/*   if A op B goto L_body                                             */
/*   goto L_exit                                                        */
/*   L_body:  <body>                                                   */
/*   goto L_check                                                       */
/*   L_exit:                                                            */
/* ================================================================== */

while_head
    : WHILE LPAREN {
        char *lcheck = dup64(new_label());
        char *lexit  = dup64(new_label());
        tac_emit_label(lcheck);
        push_loop(lexit, lcheck);
        /* lcheck and lexit now owned by loop stack */
        free(lcheck);
        free(lexit);
    }
    ;

while_stmt
    : while_head cond_expr RPAREN {
        char *lbody = dup64(new_label());
        patch_cond(lbody, loop_exit[loop_top-1]);
        tac_emit_label(lbody);
        free(lbody);
        free($2);
    }
    block {
        tac_emit_goto(loop_check[loop_top-1]);
        tac_emit_label(loop_exit[loop_top-1]);
        pop_loop();
    }
    ;

/* ================================================================== */
/* FOR                                                                  */
/*                                                                      */
/* TAC layout:                                                          */
/*   <init>                                                             */
/*   L_check:                                                           */
/*   if A op B goto L_body                                             */
/*   goto L_exit                                                        */
/*   L_body:  <body>  <update>                                         */
/*   goto L_check                                                       */
/*   L_exit:                                                            */
/* ================================================================== */

for_stmt
    : FOR LPAREN for_init SEMI {
        char *lcheck = dup64(new_label());
        char *lexit  = dup64(new_label());
        tac_emit_label(lcheck);
        push_loop(lexit, lcheck);
        free(lcheck);
        free(lexit);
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
    : INT IDENT ASSIGN expr { tac_emit_assign($2,$4); free($2); free($4); }
    | IDENT ASSIGN expr     { tac_emit_assign($1,$3); free($1); free($3); }
    | /* empty */
    ;

for_update
    : IDENT ASSIGN expr {
        tac_emit_assign($1,$3); free($1); free($3);
    }
    | IDENT PLUS PLUS {
        char t[64]; strncpy(t, new_temp(), 63);
        tac_emit_binop(t, $1, "+", "1");
        tac_emit_assign($1, t);
        free($1);
    }
    | IDENT MINUS MINUS {
        char t[64]; strncpy(t, new_temp(), 63);
        tac_emit_binop(t, $1, "-", "1");
        tac_emit_assign($1, t);
        free($1);
    }
    | /* empty */
    ;

/* ================================================================== */
/* DO-WHILE                                                             */
/*                                                                      */
/* TAC layout:                                                          */
/*   L_body:  <body>                                                   */
/*   if A op B goto L_body                                             */
/*   goto L_exit                                                        */
/*   L_exit:                                                            */
/* ================================================================== */

do_while_stmt
    : DO {
        char *lbody = dup64(new_label());
        char *lexit = dup64(new_label());
        tac_emit_label(lbody);
        push_loop(lexit, lbody);
        free(lbody);
        free(lexit);
    }
    block WHILE LPAREN cond_expr RPAREN SEMI {
        /* true → back to L_body (loop_check), false → L_exit */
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
        if (!loop_top) { fprintf(stderr, "break outside loop at line %d\n", yylineno); exit(1); }
        tac_emit_goto(loop_exit[loop_top-1]);
    }
    ;

continue_stmt
    : CONTINUE SEMI {
        if (!loop_top) { fprintf(stderr, "continue outside loop at line %d\n", yylineno); exit(1); }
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
/* Every leaf emits exactly two instructions:                          */
/*   if A op B goto __    <- result patched by caller to L_true        */
/*   goto __              <- arg1   patched by caller to L_false       */
/*                                                                      */
/* AND / OR wire multiple pairs by reordering the instruction stream.  */
/* ================================================================== */

cond_expr
    : expr GT  expr { tac_emit_ifgoto($1,">", $3,"__"); tac_emit_goto("__"); free($1);free($3); $$ = strdup(""); }
    | expr LT  expr { tac_emit_ifgoto($1,"<", $3,"__"); tac_emit_goto("__"); free($1);free($3); $$ = strdup(""); }
    | expr GEQ expr { tac_emit_ifgoto($1,">=", $3,"__"); tac_emit_goto("__"); free($1);free($3); $$ = strdup(""); }
    | expr LEQ expr { tac_emit_ifgoto($1,"<=", $3,"__"); tac_emit_goto("__"); free($1);free($3); $$ = strdup(""); }
    | expr EQ  expr { tac_emit_ifgoto($1,"==", $3,"__"); tac_emit_goto("__"); free($1);free($3); $$ = strdup(""); }
    | expr NEQ expr { tac_emit_ifgoto($1,"!=", $3,"__"); tac_emit_goto("__"); free($1);free($3); $$ = strdup(""); }

    /*
     * AND short-circuit:
     *
     * Before reduction, tac_list has:
     *   [-4] if A op B goto __
     *   [-3] goto __
     *   [-2] if C op D goto __
     *   [-1] goto __
     *
     * We want:
     *   if A op B goto L_right   (left true  → check right)
     *   goto L_false_final       (left false → overall false)
     *   L_right:
     *   if C op D goto __        (caller patches → L_body)
     *   goto __                  (caller patches → L_exit)
     *
     * Steps:
     *   1. Save right pair
     *   2. Rewind tac_count -= 2
     *   3. Patch left:  result=L_right, arg1=L_false_and
     *   4. Emit L_right label
     *   5. Re-emit right pair with __ (caller patches)
     *   6. Emit L_false_and label (fall-through to L_exit after caller patch)
     */
    | cond_expr AND cond_expr {
        char *lright     = dup64(new_label());
        char *lfalse_and = dup64(new_label());

        TACInstr rc = tac_list[tac_count-2];
        TACInstr rg = tac_list[tac_count-1];
        tac_count -= 2;

        strncpy(tac_list[tac_count-2].result, lright,     MAX_NAME-1);
        strncpy(tac_list[tac_count-1].arg1,   lfalse_and, MAX_NAME-1);

        tac_emit_label(lright);

        rc.line = tac_count + 1;
        rg.line = tac_count + 2;
        tac_list[tac_count++] = rc;
        tac_list[tac_count++] = rg;

        /* lfalse_and is emitted after the right pair so that when the
           caller patches right's false-goto to L_exit, lfalse_and
           (which left's false-goto jumps to) immediately precedes L_exit
           and falls through correctly */
        tac_emit_label(lfalse_and);

        free(lright); free(lfalse_and);
        free($1); free($3);
        $$ = strdup("");
    }

    /*
     * OR short-circuit:
     *
     * We want:
     *   if A op B goto __        (caller patches → L_body, i.e. true)
     *   goto L_right             (left false → check right)
     *   L_right:
     *   if C op D goto __        (caller patches → L_body)
     *   goto __                  (caller patches → L_exit)
     *
     * Steps:
     *   1. Save right pair
     *   2. Rewind tac_count -= 2
     *   3. Patch left false-goto to L_right (left true stays __ for caller)
     *   4. Emit L_right label
     *   5. Re-emit right pair with __ (caller patches both)
     */
    | cond_expr OR cond_expr {
        char *lright = dup64(new_label());

        TACInstr rc = tac_list[tac_count-2];
        TACInstr rg = tac_list[tac_count-1];
        tac_count -= 2;

        strncpy(tac_list[tac_count-1].arg1, lright, MAX_NAME-1);

        tac_emit_label(lright);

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
    | IDENT              { $$ = $1; }
    | NUMBER             { $$ = $1; }
    ;

%%

void yyerror(const char *s) {
    fprintf(stderr, "Syntax error at line %d: %s\n", yylineno, s);
    exit(1);
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "Usage: %s <input.java>\n", argv[0]);
        fprintf(stderr, "  e.g. %s tests/input/if_else.java\n", argv[0]);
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
