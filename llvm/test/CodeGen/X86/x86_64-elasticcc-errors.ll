; RUN: split-file %s %t
; RUN: not llc -mtriple=x86_64-unknown-linux-gnu < %t/varargs.ll 2>&1 | FileCheck %s --check-prefix=VARARGS
; RUN: not llc -mtriple=x86_64-pc-windows-msvc < %t/win64.ll 2>&1 | FileCheck %s --check-prefix=WIN64

;--- varargs.ll
; VARARGS: x86_64_elasticcc does not support varargs
define cc 128 void @f(i64 %a, ...) {
  ret void
}

;--- win64.ll
; WIN64: x86_64_elasticcc is only supported on SysV x86-64 targets
define cc 128 void @f(i64 %a) {
  ret void
}
