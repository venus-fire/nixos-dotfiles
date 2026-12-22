/* Drop the client-side titlebar Ares installs on its own GtkWindow.
 *
 * The Flutter Linux template (the app's my_application.cc) creates a
 * GtkHeaderBar, calls gtk_header_bar_set_show_close_button(TRUE) and attaches it
 * with gtk_window_set_titlebar(). GTK_CSD=0 cannot undo that — it only affects
 * the decorations GTK would have drawn on its own — so the titlebar strip stays.
 *
 * Interposing gtk_window_set_titlebar() and doing nothing makes the call a no-op:
 * the window ends up with no titlebar widget, and with GTK_CSD=0 GTK adds no
 * substitute decorations. On a compositor that draws none either (niri) the
 * window is frameless and the app owns its full surface.
 *
 * The unused GtkHeaderBar is never parented, so GTK just drops it with the
 * window — no leak worth caring about for a strip we are removing on purpose.
 */
void gtk_window_set_titlebar(void *window, void *titlebar)
{
  (void) window;
  (void) titlebar;
}
