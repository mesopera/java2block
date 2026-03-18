%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "tac.h"
#include "y.tab.h"

void yyerror(const char *s);
%}

%option noyywrap
%option yylineno
%option yylineno

DIGIT   [0-9]
ALPHA   [a-zA-Z_]
ALNUM   [a-zA-Z0-9_]

%%

[ \t\r]+        { /* skip whitespace */ }
"\n"            { yylineno++; }
"//"[^\n]*      { /* single-line comment */ }

"int"           { return INT; }
"if"            { return IF; }
"else"          { return ELSE; }
"while"         { return WHILE; }
"for"           { return FOR; }
"do"            { return DO; }
"break"         { return BREAK; }
"continue"      { return CONTINUE; }
"return"        { return RETURN; }

"+"             { return PLUS; }
"-"             { return MINUS; }
"*"             { return MUL; }
"/"             { return DIV; }
"%"             { return MOD; }
"="             { return ASSIGN; }
"=="            { return EQ; }
"!="            { return NEQ; }
">="            { return GEQ; }
"<="            { return LEQ; }
">"             { return GT; }
"<"             { return LT; }
"&&"            { return AND; }
"||"            { return OR; }
"!"             { return NOT; }

"("             { return LPAREN; }
")"             { return RPAREN; }
"{"             { return LBRACE; }
"}"             { return RBRACE; }
";"             { return SEMI; }

{ALPHA}{ALNUM}* {
    yylval.sval = strdup(yytext);
    return IDENT;
}

{DIGIT}+ {
    yylval.sval = strdup(yytext);
    return NUMBER;
}

.               {
    fprintf(stderr, "Lexical error at line %d: unrecognized character '%s'\n", yylineno, yytext);
    exit(1);
}

%%
