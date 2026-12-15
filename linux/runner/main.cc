#include "my_application.h"

int main(int argc, char** argv) {
  g_autoptr(MyApplication) app = my_application_new();
  // app_links expects a URI. Resolve relative paths in the launching process.
  g_auto(GStrv) args = g_strdupv(argv);
  if (argc > 1 && !g_str_has_prefix(args[1], "-")) {
    g_autoptr(GFile) file = g_file_new_for_commandline_arg(args[1]);
    g_free(args[1]);
    args[1] = g_file_get_uri(file);
  }
  return g_application_run(G_APPLICATION(app), argc, args);
}
