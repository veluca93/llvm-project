; RUN: llc -mtriple=x86_64-unknown-linux-gnu -O2 < %s | FileCheck %s

; Tests for the experimental elastic x86-64 calling convention (cc 128): SysV
; plus R12-R15 as integer argument registers 7-10, XMM8-XMM15 as vector
; argument registers 9-16, and up to 13 GPR / 16 XMM return registers. R12-R15
; are callee-saved unless a call uses them for arguments or return values.

declare cc 128 i64 @ext10(i64, i64, i64, i64, i64, i64, i64, i64, i64, i64)
declare cc 128 i64 @ext6(i64, i64, i64, i64, i64, i64)
declare cc 128 { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } @ext_ret10()
declare cc 128 void @ext_i128(i64, i64, i64, i64, i64, i64, i64, i64, i64, i128)
declare cc 128 void @ext_byval(i64, i64, i64, i64, i64, i64, i64, ptr byval({ i64, i64 }) align 8)
declare void @cfun()

; Arguments 7-10 arrive in R12-R15, which are not callee-saved here.
define cc 128 i64 @sum10(i64 %a, i64 %b, i64 %c, i64 %d, i64 %e, i64 %f, i64 %g, i64 %h, i64 %i, i64 %j) nounwind {
; CHECK-LABEL: sum10:
; CHECK-NOT:   push
; CHECK-DAG:   %r12
; CHECK-DAG:   %r13
; CHECK-DAG:   %r14
; CHECK-DAG:   %r15
; CHECK-NOT:   pop
; CHECK:       retq
  %1 = add i64 %a, %b
  %2 = add i64 %1, %c
  %3 = add i64 %2, %d
  %4 = add i64 %3, %e
  %5 = add i64 %4, %f
  %6 = add i64 %5, %g
  %7 = add i64 %6, %h
  %8 = add i64 %7, %i
  %9 = add i64 %8, %j
  ret i64 %9
}

; With 7 arguments R12 is an argument register and is not saved, but R13-R15
; are still callee-saved and must be saved if used.
define cc 128 i64 @seven_calls_c(i64 %a, i64 %b, i64 %c, i64 %d, i64 %e, i64 %f, i64 %g) nounwind {
; CHECK-LABEL: seven_calls_c:
; CHECK-NOT:   pushq %r12
; CHECK:       pushq %r13
; CHECK-NOT:   pushq %r12
; CHECK:       callq cfun
; CHECK-NOT:   popq %r12
; CHECK:       retq
  call void @cfun()
  %1 = add i64 %a, %g
  %2 = add i64 %1, %b
  %3 = add i64 %2, %c
  %4 = add i64 %3, %d
  %5 = add i64 %4, %e
  %6 = add i64 %5, %f
  ret i64 %6
}

; A 2-argument function preserves R12-R15, and a call with 10 arguments
; clobbers them, so it has to save them.
define cc 128 i64 @live_across(i64 %x, i64 %y) nounwind {
; CHECK-LABEL: live_across:
; CHECK-DAG:   pushq %r12
; CHECK-DAG:   pushq %r13
; CHECK-DAG:   pushq %r14
; CHECK-DAG:   pushq %r15
; CHECK:       movl $7, %r12d
; CHECK-NEXT:  movl $8, %r13d
; CHECK-NEXT:  movl $9, %r14d
; CHECK-NEXT:  movl $10, %r15d
; CHECK-NEXT:  callq ext10
; CHECK-NEXT:  addq %rbx, %rbp
; CHECK:       popq %r12
; CHECK:       retq
  %r = call cc 128 i64 @ext10(i64 1, i64 2, i64 3, i64 4, i64 5, i64 6, i64 7, i64 8, i64 9, i64 10)
  %s = add i64 %r, %x
  %t = add i64 %s, %y
  ret i64 %t
}

; A call with at most 6 integer arguments clobbers no callee-saved registers,
; exactly like SysV.
define cc 128 i64 @live_across6(i64 %x, i64 %y) nounwind {
; CHECK-LABEL: live_across6:
; CHECK-NOT:   pushq %r12
; CHECK-NOT:   pushq %r13
; CHECK:       callq ext6
; CHECK:       retq
  %r = call cc 128 i64 @ext6(i64 1, i64 2, i64 3, i64 4, i64 5, i64 6)
  %s = add i64 %r, %x
  %t = add i64 %s, %y
  ret i64 %t
}

; Up to 13 integer return values: RAX, RDX, RCX, RSI, RDI, R8-R15.
define cc 128 { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } @ret13(i64 %x) nounwind {
; CHECK-LABEL: ret13:
; CHECK-NOT:   push
; CHECK-DAG:   movq %rdi, %rax
; CHECK-DAG:   movl $1, %edx
; CHECK-DAG:   movl $2, %ecx
; CHECK-DAG:   movl $3, %esi
; CHECK-DAG:   movl $4, %edi
; CHECK-DAG:   movl $5, %r8d
; CHECK-DAG:   movl $6, %r9d
; CHECK-DAG:   movl $7, %r10d
; CHECK-DAG:   movl $8, %r11d
; CHECK-DAG:   movl $9, %r12d
; CHECK-DAG:   movl $10, %r13d
; CHECK-DAG:   movl $11, %r14d
; CHECK-DAG:   movl $12, %r15d
; CHECK-NOT:   pop
; CHECK:       retq
  %a0 = insertvalue { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } poison, i64 %x, 0
  %a1 = insertvalue { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } %a0, i64 1, 1
  %a2 = insertvalue { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } %a1, i64 2, 2
  %a3 = insertvalue { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } %a2, i64 3, 3
  %a4 = insertvalue { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } %a3, i64 4, 4
  %a5 = insertvalue { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } %a4, i64 5, 5
  %a6 = insertvalue { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } %a5, i64 6, 6
  %a7 = insertvalue { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } %a6, i64 7, 7
  %a8 = insertvalue { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } %a7, i64 8, 8
  %a9 = insertvalue { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } %a8, i64 9, 9
  %a10 = insertvalue { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } %a9, i64 10, 10
  %a11 = insertvalue { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } %a10, i64 11, 11
  %a12 = insertvalue { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } %a11, i64 12, 12
  ret { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } %a12
}

; A call returning in R12/R13 clobbers them in the caller.
define cc 128 i64 @call_ret10(i64 %x) nounwind {
; CHECK-LABEL: call_ret10:
; CHECK-DAG:   pushq %r12
; CHECK-DAG:   pushq %rbx
; CHECK:       callq ext_ret10
; CHECK:       retq
  %r = call cc 128 { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } @ext_ret10()
  %v = extractvalue { i64, i64, i64, i64, i64, i64, i64, i64, i64, i64 } %r, 9
  %s = add i64 %v, %x
  ret i64 %s
}

; Vector arguments 9-12 arrive in XMM8-XMM11.
define cc 128 <2 x i64> @vec12(<2 x i64> %a, <2 x i64> %b, <2 x i64> %c, <2 x i64> %d, <2 x i64> %e, <2 x i64> %f, <2 x i64> %g, <2 x i64> %h, <2 x i64> %i, <2 x i64> %j, <2 x i64> %k, <2 x i64> %l) nounwind {
; CHECK-LABEL: vec12:
; CHECK-NOT:   (%rsp)
; CHECK-DAG:   %xmm8
; CHECK-DAG:   %xmm9
; CHECK-DAG:   %xmm10
; CHECK-DAG:   %xmm11
; CHECK:       retq
  %1 = add <2 x i64> %a, %i
  %2 = add <2 x i64> %1, %j
  %3 = add <2 x i64> %2, %k
  %4 = add <2 x i64> %3, %l
  ret <2 x i64> %4
}

; Up to 16 vector return values.
define cc 128 { <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64> } @vecret10(<2 x i64> %a) nounwind {
; CHECK-LABEL: vecret10:
; CHECK-NOT:   (%rdi)
; CHECK:       %xmm9
; CHECK:       retq
  %r0 = insertvalue { <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64> } poison, <2 x i64> %a, 0
  %r1 = insertvalue { <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64> } %r0, <2 x i64> %a, 9
  ret { <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64>, <2 x i64> } %r1
}

; Sibcalls are fine when the callee clobbers no register the caller preserves.
define cc 128 i64 @tail6(i64 %a, i64 %b, i64 %c, i64 %d, i64 %e, i64 %f) nounwind {
; CHECK-LABEL: tail6:
; CHECK:       jmp ext6{{.*}} # TAILCALL
  %r = tail call cc 128 i64 @ext6(i64 %b, i64 %a, i64 %c, i64 %d, i64 %e, i64 %f)
  ret i64 %r
}

; ... but not when the callee clobbers R12-R15 that the caller must preserve.
define cc 128 i64 @tail_more(i64 %a, i64 %b) nounwind {
; CHECK-LABEL: tail_more:
; CHECK:       callq ext10
; CHECK-NOT:   TAILCALL
; CHECK:       retq
  %r = tail call cc 128 i64 @ext10(i64 %a, i64 %b, i64 3, i64 4, i64 5, i64 6, i64 7, i64 8, i64 9, i64 10)
  ret i64 %r
}

; Forwarding the caller's own R12-R15 arguments is a valid sibcall.
define cc 128 i64 @tail_forward(i64 %a, i64 %b, i64 %c, i64 %d, i64 %e, i64 %f, i64 %g, i64 %h, i64 %i, i64 %j) nounwind {
; CHECK-LABEL: tail_forward:
; CHECK:       jmp ext10{{.*}} # TAILCALL
  %r = tail call cc 128 i64 @ext10(i64 %b, i64 %a, i64 %c, i64 %d, i64 %e, i64 %f, i64 %g, i64 %h, i64 %i, i64 %j)
  ret i64 %r
}

; An i128 that does not fit in the remaining argument registers goes to the
; stack instead of being split, and R15 stays unused.
define cc 128 void @call_i128(i128 %v) nounwind {
; CHECK-LABEL: call_i128:
; CHECK:       movl $9, %r14d
; CHECK-NOT:   %r15
; CHECK:       pushq
; CHECK-NEXT:  pushq
; CHECK-NEXT:  callq ext_i128
  call cc 128 void @ext_i128(i64 1, i64 2, i64 3, i64 4, i64 5, i64 6, i64 7, i64 8, i64 9, i128 %v)
  ret void
}

; byval arguments are copied to the stack, not passed in registers.
define cc 128 void @call_byval(ptr %p) nounwind {
; CHECK-LABEL: call_byval:
; CHECK:       movl $7, %r12d
; CHECK:       callq ext_byval
  call cc 128 void @ext_byval(i64 1, i64 2, i64 3, i64 4, i64 5, i64 6, i64 7, ptr byval({ i64, i64 }) align 8 %p)
  ret void
}

; An i32 argument in R12D makes the callee clobber all of R12, so a 64-bit value
; that is live across the call must not stay in R12 (the regmask must clear the
; super-registers of R12D too).
declare cc 128 void @ext_i32_r12(i64, i64, i64, i64, i64, i64, i32)
define cc 128 i64 @live_across_i32_arg(i64 %x) nounwind {
; CHECK-LABEL: live_across_i32_arg:
; CHECK:       pushq %r12
; CHECK:       movl $7, %r12d
; CHECK-NEXT:  callq ext_i32_r12
; CHECK-NOT:   %r12
; CHECK:       popq %r12
; CHECK:       retq
  %v = call i64 asm "", "={r12},0"(i64 %x)
  call cc 128 void @ext_i32_r12(i64 1, i64 2, i64 3, i64 4, i64 5, i64 6, i32 7)
  %w = call i64 asm "", "=r,0"(i64 %v)
  ret i64 %w
}
