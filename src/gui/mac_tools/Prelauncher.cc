// SPDX-License-Identifier: BSD-3-Clause
#include "base/init_mozc.h"
#include "base/run_level.h"

int RunPrelaunchProcesses(int argc, char **argv);

int main(int argc, char **argv) {
  mozc::InitMozc(argv[0], &argc, &argv);
  return mozc::RunLevel::IsValidClientRunLevel() ? RunPrelaunchProcesses(argc, argv) : 1;
}
