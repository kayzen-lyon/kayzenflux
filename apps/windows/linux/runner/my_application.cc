#include "my_application.h"

#include <flutter_linux/flutter_linux.h>

#include <cstring>

#include "flutter/generated_plugin_registrant.h"

// Fenêtre, notifications, progression et liens : même canal que sous Windows et macOS
// (lib/services/shell.dart).

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  GtkWindow* window;
  GtkWidget* view;
  FlMethodChannel* channel;
  GDBusConnection* bus;
  GdkEvent* last_press;
  gulong clipboard_handler;
  guint notification_signal;
  guint32 notification;
  gboolean ready;     // le canal répond
  gboolean placed;    // l'application a choisi la place de la fenêtre
  gboolean rendered;  // première image prête
  GdkRectangle normal;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static void send(MyApplication* self, const char* method, FlValue* value) {
  g_autoptr(FlValue) args = value;
  if (self->channel != nullptr && self->ready) fl_method_channel_invoke_method(self->channel, method, args, nullptr, nullptr, nullptr);
}

static void present(MyApplication* self) {
  gtk_window_deiconify(self->window);
  gtk_window_present_with_time(self->window, static_cast<guint32>(g_get_monotonic_time() / 1000));
}

// La fenêtre apparaît placée et dessinée, jamais vide.
static void reveal_window(MyApplication* self) {
  if (self->placed && self->rendered) gtk_widget_show(GTK_WIDGET(self->window));
}

static void first_frame_cb(MyApplication* self, FlView*) {
  self->rendered = TRUE;
  reveal_window(self);
}

static gboolean reveal_anyway(gpointer data) {
  first_frame_cb(MY_APPLICATION(data), nullptr);
  return G_SOURCE_REMOVE;
}

static const char* text(FlValue* map, const char* key) {
  FlValue* v = map != nullptr && fl_value_get_type(map) == FL_VALUE_TYPE_MAP ? fl_value_lookup_string(map, key) : nullptr;
  return v != nullptr && fl_value_get_type(v) == FL_VALUE_TYPE_STRING ? fl_value_get_string(v) : "";
}

static gboolean is_zoomed(MyApplication* self) {
  return gtk_window_is_maximized(self->window);
}

static void place(MyApplication* self, FlValue* list) {
  GdkDisplay* display = gdk_display_get_default();
  int v[5] = {0, 0, 0, 0, 0};
  if (list != nullptr && fl_value_get_type(list) == FL_VALUE_TYPE_LIST && fl_value_get_length(list) == 5) {
    for (int i = 0; i < 5; i++) v[i] = static_cast<int>(fl_value_get_int(fl_value_get_list_value(list, i)));
  }
  gboolean known = FALSE;
  for (int i = 0; i < gdk_display_get_n_monitors(display); i++) {
    GdkRectangle area, wanted = {v[0], v[1], v[2], v[3]};
    gdk_monitor_get_workarea(gdk_display_get_monitor(display, i), &area);
    known = known || (v[2] >= 200 && gdk_rectangle_intersect(&area, &wanted, nullptr));
  }
  if (known) {
    gtk_window_move(self->window, v[0], v[1]);
    gtk_window_resize(self->window, v[2], v[3]);
    if (v[4] == 1) gtk_window_maximize(self->window);
  } else {
    // Premier lancement ou écran débranché : fenêtre centrée, jamais plus grande que l'écran.
    GdkMonitor* monitor = gdk_display_get_primary_monitor(display);
    if (monitor == nullptr) monitor = gdk_display_get_monitor(display, 0);
    GdkRectangle area = {0, 0, 1360, 900};
    if (monitor != nullptr) gdk_monitor_get_workarea(monitor, &area);
    gtk_window_resize(self->window, MIN(1360, area.width - 40), MIN(900, area.height - 40));
    gtk_window_set_position(self->window, GTK_WIN_POS_CENTER);
  }
  if (!self->placed) g_timeout_add(2500, reveal_anyway, self);
  self->placed = TRUE;
  reveal_window(self);
}

static void drag(MyApplication* self) {
  if (self->last_press == nullptr) return;
  GdkEventButton* press = &self->last_press->button;
  // Le gestionnaire de fenêtres garde le relâchement du bouton : Flutter le reçoit donc d'ici.
  GdkEvent* release = gdk_event_copy(self->last_press);
  release->type = GDK_BUTTON_RELEASE;
  release->button.state |= GDK_BUTTON1_MASK;
  gtk_main_do_event(release);
  gdk_event_free(release);
  gtk_window_begin_move_drag(self->window, static_cast<int>(press->button), static_cast<int>(press->x_root), static_cast<int>(press->y_root), press->time);
}

static gboolean remember_press(GSignalInvocationHint*, guint count, const GValue* values, gpointer data) {
  MyApplication* self = MY_APPLICATION(data);
  auto* event = count > 1 ? static_cast<GdkEvent*>(g_value_get_boxed(&values[1])) : nullptr;
  if (event != nullptr && event->type == GDK_BUTTON_PRESS && event->button.button == 1) {
    g_clear_pointer(&self->last_press, gdk_event_free);
    self->last_press = gdk_event_copy(event);
  }
  return TRUE;
}

static void notification_clicked(GDBusConnection*, const gchar*, const gchar*, const gchar*, const gchar*, GVariant* args, gpointer data) {
  MyApplication* self = MY_APPLICATION(data);
  guint32 id = 0;
  g_variant_get_child(args, 0, "u", &id);
  if (id == 0 || id != self->notification) return;
  present(self);
  send(self, "notificationClick", nullptr);
}

static void notify(MyApplication* self, const char* title, const char* body) {
  if (self->bus == nullptr) return;
  if (self->notification_signal == 0) {
    self->notification_signal = g_dbus_connection_signal_subscribe(self->bus, nullptr, "org.freedesktop.Notifications", "ActionInvoked", "/org/freedesktop/Notifications", nullptr,
                                                                   G_DBUS_SIGNAL_FLAGS_NONE, notification_clicked, self, nullptr);
  }
  g_autofree gchar* safe = g_markup_escape_text(body, -1);
  GVariantBuilder actions, hints;
  g_variant_builder_init(&actions, G_VARIANT_TYPE("as"));
  g_variant_builder_add(&actions, "s", "default");
  g_variant_builder_add(&actions, "s", "Ouvrir");
  g_variant_builder_init(&hints, G_VARIANT_TYPE("a{sv}"));
  g_variant_builder_add(&hints, "{sv}", "desktop-entry", g_variant_new_string("kayzen-flux"));
  g_dbus_connection_call(
      self->bus, "org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications", "Notify",
      g_variant_new("(susssasa{sv}i)", "KAYZEN Flux", self->notification, "kayzen-flux", title, safe, &actions, &hints, -1), G_VARIANT_TYPE("(u)"), G_DBUS_CALL_FLAGS_NONE, 5000, nullptr,
      [](GObject* source, GAsyncResult* res, gpointer data) {
        g_autoptr(MyApplication) app = MY_APPLICATION(data);
        g_autoptr(GVariant) reply = g_dbus_connection_call_finish(G_DBUS_CONNECTION(source), res, nullptr);
        if (reply != nullptr) g_variant_get(reply, "(u)", &app->notification);
      },
      g_object_ref(self));
}

// Barre sur l'icône du lanceur (GNOME avec Dash to Dock, Ubuntu, KDE).
static void progress(MyApplication* self, const char* state, FlValue* value) {
  if (self->bus == nullptr) return;
  const gint64 v = value != nullptr && fl_value_get_type(value) == FL_VALUE_TYPE_INT ? fl_value_get_int(value) : -1;
  GVariantBuilder props;
  g_variant_builder_init(&props, G_VARIANT_TYPE("a{sv}"));
  g_variant_builder_add(&props, "{sv}", "progress", g_variant_new_double(v < 0 ? 0 : v / 1000.0));
  g_variant_builder_add(&props, "{sv}", "progress-visible", g_variant_new_boolean(strcmp(state, "none") != 0 && v >= 0));
  g_dbus_connection_emit_signal(self->bus, nullptr, "/fr/kayzen/flux", "com.canonical.Unity.LauncherEntry", "Update",
                                g_variant_new("(sa{sv})", "application://kayzen-flux.desktop", &props), nullptr);
}

static gboolean open_target(MyApplication* self, const char* target) {
  g_autofree gchar* uri = g_path_is_absolute(target) ? g_filename_to_uri(target, nullptr, nullptr) : g_strdup(target);
  return uri != nullptr && gtk_show_uri_on_window(self->window, uri, GDK_CURRENT_TIME, nullptr);
}

static void reveal_file(MyApplication* self, const char* path) {
  g_autofree gchar* uri = g_filename_to_uri(path, nullptr, nullptr);
  if (uri != nullptr && self->bus != nullptr) {
    const gchar* uris[] = {uri, nullptr};
    g_autoptr(GVariant) reply = g_dbus_connection_call_sync(self->bus, "org.freedesktop.FileManager1", "/org/freedesktop/FileManager1", "org.freedesktop.FileManager1", "ShowItems",
                                                            g_variant_new("(^ass)", uris, ""), nullptr, G_DBUS_CALL_FLAGS_NONE, 3000, nullptr, nullptr);
    if (reply != nullptr) return;
  }
  g_autofree gchar* folder = g_path_get_dirname(path);
  open_target(self, folder);
}

static FlValue* info() {
  gboolean animations = TRUE;
  g_object_get(gtk_settings_get_default(), "gtk-enable-animations", &animations, nullptr);
  const gchar* folder = g_get_user_special_dir(G_USER_DIRECTORY_DOWNLOAD);
  g_autofree gchar* fallback = g_build_filename(g_get_home_dir(), "Downloads", nullptr);
  FlValue* map = fl_value_new_map();
  fl_value_set_string_take(map, "animations", fl_value_new_bool(animations));
  fl_value_set_string_take(map, "downloads", fl_value_new_string(folder != nullptr ? folder : fallback));
  return map;
}

static void method_call_cb(FlMethodChannel*, FlMethodCall* call, gpointer data) {
  MyApplication* self = MY_APPLICATION(data);
  const gchar* name = fl_method_call_get_name(call);
  FlValue* args = fl_method_call_get_args(call);
  const gboolean on = args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_BOOL && fl_value_get_bool(args);
  const gchar* target = args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_STRING ? fl_value_get_string(args) : "";
  g_autoptr(FlValue) result = nullptr;
  if (strcmp(name, "info") == 0) {
    self->ready = TRUE;
    result = info();
  } else if (strcmp(name, "minimize") == 0) {
    gtk_window_iconify(self->window);
  } else if (strcmp(name, "toggleMaximize") == 0) {
    is_zoomed(self) ? gtk_window_unmaximize(self->window) : gtk_window_maximize(self->window);
  } else if (strcmp(name, "drag") == 0) {
    drag(self);
  } else if (strcmp(name, "fullscreen") == 0) {
    on ? gtk_window_fullscreen(self->window) : gtk_window_unfullscreen(self->window);
  } else if (strcmp(name, "hide") == 0) {
    gtk_widget_hide(GTK_WIDGET(self->window));
  } else if (strcmp(name, "show") == 0) {
    present(self);
  } else if (strcmp(name, "quit") == 0) {
    // Différé : le moteur Flutter ne doit pas être détruit pendant qu'il nous appelle.
    g_idle_add([](gpointer app) -> gboolean {
      gtk_widget_destroy(GTK_WIDGET(MY_APPLICATION(app)->window));
      return G_SOURCE_REMOVE;
    }, self);
  } else if (strcmp(name, "getPlacement") == 0) {
    const GdkRectangle& r = self->normal;
    if (r.width > 0) {
      const int64_t v[5] = {r.x, r.y, r.width, r.height, is_zoomed(self)};
      result = fl_value_new_list();
      for (int64_t n : v) fl_value_append_take(result, fl_value_new_int(n));
    }
  } else if (strcmp(name, "setPlacement") == 0) {
    place(self, args);
  } else if (strcmp(name, "notify") == 0) {
    notify(self, text(args, "title"), text(args, "body"));
  } else if (strcmp(name, "progress") == 0) {
    progress(self, text(args, "state"), fl_value_lookup_string(args, "value"));
  } else if (strcmp(name, "watchClipboard") == 0) {
    GtkClipboard* clipboard = gtk_clipboard_get(GDK_SELECTION_CLIPBOARD);
    if (on && self->clipboard_handler == 0) {
      self->clipboard_handler = g_signal_connect_swapped(clipboard, "owner-change", G_CALLBACK(+[](MyApplication* app) { send(app, "clipboard", nullptr); }), self);
    } else if (!on && self->clipboard_handler != 0) {
      g_signal_handler_disconnect(clipboard, self->clipboard_handler);
      self->clipboard_handler = 0;
    }
  } else if (strcmp(name, "open") == 0) {
    result = fl_value_new_bool(open_target(self, target));
  } else if (strcmp(name, "reveal") == 0) {
    reveal_file(self, target);
  } else {
    fl_method_call_respond_not_implemented(call, nullptr);
    return;
  }
  fl_method_call_respond_success(call, result, nullptr);
}

static gboolean configure_cb(MyApplication* self, GdkEvent*, GtkWidget*) {
  const GdkWindowState hidden = static_cast<GdkWindowState>(GDK_WINDOW_STATE_MAXIMIZED | GDK_WINDOW_STATE_FULLSCREEN | GDK_WINDOW_STATE_ICONIFIED);
  GdkWindow* gdk = gtk_widget_get_window(GTK_WIDGET(self->window));
  if (self->placed && gdk != nullptr && (gdk_window_get_state(gdk) & hidden) == 0) {
    gtk_window_get_position(self->window, &self->normal.x, &self->normal.y);
    gtk_window_get_size(self->window, &self->normal.width, &self->normal.height);
    send(self, "moved", nullptr);
  }
  return FALSE;
}

static gboolean state_cb(MyApplication* self, GdkEventWindowState* event, GtkWidget*) {
  if (event->changed_mask & GDK_WINDOW_STATE_MAXIMIZED) send(self, "maximized", fl_value_new_bool((event->new_window_state & GDK_WINDOW_STATE_MAXIMIZED) != 0));
  if (event->changed_mask & GDK_WINDOW_STATE_FOCUSED) send(self, "focused", fl_value_new_bool((event->new_window_state & GDK_WINDOW_STATE_FOCUSED) != 0));
  return FALSE;
}

static gboolean delete_cb(MyApplication* self, GdkEvent*, GtkWidget*) {
  if (!self->ready) return FALSE;
  send(self, "closeRequested", nullptr);
  return TRUE;
}

static void create_window(MyApplication* self) {
  GtkWindow* window = GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(self)));
  self->window = window;
  gtk_window_set_title(window, "KAYZEN Flux");
  gtk_window_set_icon_name(window, "kayzen-flux");
  gtk_window_set_default_size(window, 1360, 900);
  GdkGeometry geometry = {};
  geometry.min_width = 760;
  geometry.min_height = 560;
  gtk_window_set_geometry_hints(window, nullptr, &geometry, GDK_HINT_MIN_SIZE);
  // Barre de titre vide : l'application dessine la sienne, GTK garde les bords pour redimensionner.
  GtkWidget* bar = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
  gtk_widget_set_size_request(bar, 0, 0);
  gtk_widget_show(bar);
  gtk_window_set_titlebar(window, bar);
  g_autoptr(GtkCssProvider) css = gtk_css_provider_new();
  gtk_css_provider_load_from_data(css, "window, decoration { border-radius: 0; } box.titlebar { min-height: 0; padding: 0; margin: 0; border: none; box-shadow: none; background: none; }", -1, nullptr);
  gtk_style_context_add_provider_for_screen(gdk_screen_get_default(), GTK_STYLE_PROVIDER(css), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(project, self->dart_entrypoint_arguments);
  FlView* view = fl_view_new(project);
  self->view = GTK_WIDGET(view);
  GdkRGBA background;
  gdk_rgba_parse(&background, "#1b1614");
  fl_view_set_background_color(view, &background);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb), self);
  g_signal_connect_swapped(window, "configure-event", G_CALLBACK(configure_cb), self);
  g_signal_connect_swapped(window, "window-state-event", G_CALLBACK(state_cb), self);
  g_signal_connect_swapped(window, "delete-event", G_CALLBACK(delete_cb), self);
  g_signal_add_emission_hook(g_signal_lookup("button-press-event", GTK_TYPE_WIDGET), 0, remember_press, self, nullptr);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->channel = fl_method_channel_new(fl_engine_get_binary_messenger(fl_view_get_engine(view)), "flux/shell", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->channel, method_call_cb, self, nullptr);
  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Appelé pour le premier lancement et pour chacun des suivants : une seule fenêtre reste ouverte.
static int my_application_command_line(GApplication* application, GApplicationCommandLine* line) {
  MyApplication* self = MY_APPLICATION(application);
  int count = 0;
  g_auto(GStrv) args = g_application_command_line_get_arguments(line, &count);
  if (self->window == nullptr) {
    g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
    self->dart_entrypoint_arguments = g_strdupv(count > 0 ? args + 1 : args);
    self->bus = g_application_get_dbus_connection(application);
    create_window(self);
    return 0;
  }
  if (self->placed) present(self);
  if (count > 1) {
    g_autofree gchar* joined = g_strjoinv("\n", args + 1);
    send(self, "arguments", fl_value_new_string(joined));
  }
  return 0;
}

static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  g_clear_pointer(&self->last_press, gdk_event_free);
  g_clear_object(&self->channel);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->command_line = my_application_command_line;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Nom reconnu par le bureau pour associer la fenêtre à son icône (kayzen-flux.desktop).
  g_set_prgname("kayzen-flux");
  g_set_application_name("KAYZEN Flux");
  int flags = G_APPLICATION_HANDLES_COMMAND_LINE;
  // Essais : un dossier de données à part peut tourner à côté de l'application installée.
  if (g_getenv("KAYZEN_DATA_DIR") != nullptr) flags |= G_APPLICATION_NON_UNIQUE;
  return MY_APPLICATION(g_object_new(my_application_get_type(), "application-id", APPLICATION_ID, "flags", static_cast<GApplicationFlags>(flags), nullptr));
}
