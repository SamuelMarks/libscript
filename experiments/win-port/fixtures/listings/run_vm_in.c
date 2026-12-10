/**
 * ## Overview
 * Bytecode dispatch loop fixture for the win-port computed-goto / switch C89
 * lowering gate.
 *
 * ## Usage
 * Validated via `clang -std=c89 -fsyntax-only` in Suite E1A
 * (`e1a_cdd_eval.sh`).
 */

/**
 * ## run_vm
 * @brief Executes a minimal 4-opcode accumulator bytecode stream and returns
 * the final register value.
 */
int run_vm(const unsigned char *code, int len) {
  int pc = 0;
  int reg = 0;
  while (pc < len) {
    switch (code[pc++]) {
    case 0:
      return reg;
    case 1:
      reg += 1;
      break;
    case 2:
      reg *= 2;
      break;
    default:
      reg -= 1;
      break;
    }
  }
  return reg;
}
