#include "my_application.h"

int main(int argc, char** argv) {
  g_autoptr(MyApplication) app = my_application_new();
  g_autofree gchar* link = nullptr;
  if (argc > 1) {
    link = g_strconcat("fldanplay-arg:", argv[1], nullptr);
    argv[1] = link;
  }
  return g_application_run(G_APPLICATION(app), argc, argv);
}
