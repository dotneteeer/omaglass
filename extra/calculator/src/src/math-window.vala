/*
 * Copyright (C) 1987-2008 Sun Microsystems, Inc. All Rights Reserved.
 * Copyright (C) 2008-2012 Robert Ancell.
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later
 * version. See http://www.gnu.org/copyleft/gpl.html the full text of the
 * license.
 */

[GtkTemplate (ui = "/org/gnome/calculator/math-window.ui")]
public class MathWindow : Adw.ApplicationWindow
{
    public MathEquation equation { get; construct set; }

    private ulong changed_handler;
    private int forked_row_index = 0;
    private string saved_eq = null;

    [GtkChild]
    private unowned HistoryView history;
    [GtkChild]
    private unowned MathDisplay _display;
    public new MathDisplay display { get { return _display; } }
    [GtkChild]
    private unowned MathConverter _converter;
    public MathConverter converter { get { return _converter; } }
    [GtkChild]
    private unowned MathButtons _buttons;
    public MathButtons buttons { get { return _buttons; } }

    [GtkChild]
    private unowned Adw.ToggleGroup mode_group;
    [GtkChild]
    private unowned Gtk.Box display_box;
    [GtkChild]
    private unowned Adw.ToastOverlay toast_overlay;
    [GtkChild]
    private unowned Gtk.ToggleButton keypad_button;
    [GtkChild]
    private unowned Gtk.MenuButton primary_menu_button;

    /* Window heights the keypad needs (portrait 4×8 / landscape 8×4); below them it is hidden. */
    private const int PORTRAIT_HEIGHT = 610;
    private const int LANDSCAPE_HEIGHT = 410;
    /* Narrower than this the portrait keypad (and the header's full labels) don't fit. */
    private const int KEYPAD_WIDTH = 360;
    /* False while the window is too low for the keypad (set by breakpoints). */
    public bool keypad_fits { get; set; default = true; }
    private Settings settings;
    private SimpleAction keypad_action;

    private Gtk.EventControllerKey event_controller;
    private MathPreferencesDialog preferences_dialog;

    private const ActionEntry[] window_entries =
    {
        { "copy", copy_cb, null, null, null },
        { "paste", paste_cb, null, null, null },
        { "undo", undo_cb, null, null, null },
        { "redo", redo_cb, null, null, null },
        { "toggle-mode", toggle_mode_cb, null, null, null },
        { "clear", clear_cb, null, null, null },
        { "preferences", show_preferences_cb, null, null, null },
        { "close",close, null, null, null },
    };

    public MathWindow (Gtk.Application app, MathEquation equation)
    {
        typeof (HistoryView).ensure ();
        typeof (MathDisplay).ensure ();
        typeof (MathConverter).ensure ();
        typeof (MathButtons).ensure ();
        Object (application: app, equation: equation);
    }

    construct
    {
        notify["equation"].connect (construct_finish);
        close_request.connect (on_close_request);
        Idle.add (() => { restore_history_tape (); return Source.REMOVE; });
    }

    private void construct_finish ()
    {
        if (equation == null)
            return;

        add_action_entries (window_entries, this);
        settings = new Settings (SCHEMA_ID);
        add_action (settings.create_action ("number-format"));
        var undo_action = (SimpleAction) lookup_action ("undo");
        var redo_action = (SimpleAction) lookup_action ("redo");
        undo_action.set_enabled (false);
        redo_action.set_enabled (false);

        equation.notify["display"].connect(() => {
            undo_action.set_enabled (equation.has_undo_action);
            redo_action.set_enabled (equation.has_redo_action);
        });
        settings.bind ("number-format", equation, "number_format", SettingsBindFlags.DEFAULT);
        settings.bind ("accuracy", equation, "accuracy", SettingsBindFlags.DEFAULT);
        settings.bind ("show-zeroes", equation, "show_trailing_zeroes", SettingsBindFlags.DEFAULT);
        settings.bind ("show-thousands", equation, "show_thousands_separators", SettingsBindFlags.DEFAULT);
        settings.bind ("angle-units", equation, "angle_units", SettingsBindFlags.DEFAULT);
        /* State = keypad actually shown (wanted and fits), so the header toggle never lies. */
        keypad_action = new SimpleAction.stateful ("show-keypad", null, false);
        keypad_action.activate.connect (toggle_keypad_cb);
        add_action (keypad_action);
        settings.changed["show-keypad"].connect (update_keypad);
        notify["keypad-fits"].connect (update_keypad);
        mode_group.notify["active-name"].connect (() => {
            buttons.mode = mode_group.active_name == "conversion" ? ButtonMode.CONVERSION : ButtonMode.ADVANCED;
        });

        event_controller = new Gtk.EventControllerKey ();
        (this as Gtk.Widget)?.add_controller (event_controller);
        event_controller.key_pressed.connect (key_press_cb);
        event_controller.key_released.connect (key_release_cb);

        _display.equation.display_changed.connect (history.set_serializer);
        _display.equation.history_signal.connect (this.update_history);

        history.answer_clicked.connect (_display.insert_text);
        history.equation_clicked.connect (_display.display_text);
        history.row_added.connect (this.eq_changed_cb);
        history.set_serializer (_display.equation.serializer);

        _display.arr_key_pressed.connect (this.arr_key_pressed_cb);
        changed_handler = _display.equation.changed.connect (this.eq_changed_cb);

        _buttons.notify["mode"].connect (mode_changed_cb);
        mode_changed_cb ();

        /* The 8-column keypad needs ~580px; below that switch it to portrait instead of overflowing.
           Too low for the keypad → hide it, the display takes the window. Last matching breakpoint wins. */
        var narrow = new Adw.Breakpoint (Adw.BreakpointCondition.parse ("max-width: 580px"));
        narrow.add_setter (_buttons, "compact", true);
        add_breakpoint (narrow);
        var low = new Adw.Breakpoint (Adw.BreakpointCondition.parse ("max-height: %dpx".printf (LANDSCAPE_HEIGHT - 1)));
        low.add_setter (this, "keypad-fits", false);
        add_breakpoint (low);
        var narrow_low = new Adw.Breakpoint (Adw.BreakpointCondition.parse (
            "max-width: 580px and max-height: %dpx".printf (PORTRAIT_HEIGHT - 1)));
        narrow_low.add_setter (_buttons, "compact", true);
        narrow_low.add_setter (this, "keypad-fits", false);
        add_breakpoint (narrow_low);
        /* Narrower still: shrink, then drop header items; .slim tightens history rows. */
        string[] conds = { "max-width: %dpx".printf (KEYPAD_WIDTH - 1), "max-width: 289px", "max-width: 159px" };
        for (var level = 0; level < conds.length; level++)
        {
            var bp = new Adw.Breakpoint (Adw.BreakpointCondition.parse (conds[level]));
            bp.add_setter (_buttons, "compact", true);
            bp.add_setter (this, "keypad-fits", false);
            bp.add_setter (mode_group, "can-shrink", true);
            if (level >= 1)
            {
                bp.add_setter (mode_group, "visible", false);
                bp.add_setter (history, "slim", true);
                bp.add_setter (_display, "slim", true);
            }
            if (level >= 2)
            {
                bp.add_setter (keypad_button, "visible", false);
                bp.add_setter (primary_menu_button, "visible", false);
            }
            add_breakpoint (bp);
        }

        if (DEVELOPMENT_BUILD) {
            add_css_class ("devel");
        }
        _display.grab_focus ();

        /* While the window settles at startup, Adw.BreakpointBin replays GTK's initial
         * focus move after its breakpoint transition, which pushes focus from the input
         * to the next button. Until the user presses a key or clicks, keep the input focused. */
        var startup_focus = true;
        var first_input = new Gtk.EventControllerLegacy ();
        first_input.propagation_phase = Gtk.PropagationPhase.CAPTURE;
        first_input.event.connect ((event) => {
            var type = event.get_event_type ();
            if (type == Gdk.EventType.KEY_PRESS || type == Gdk.EventType.BUTTON_PRESS || type == Gdk.EventType.TOUCH_BEGIN)
                startup_focus = false;
            return false;
        });
        ((Gtk.Widget) this).add_controller (first_input);
        notify["focus-widget"].connect (() => {
            if (startup_focus && !(focus_widget is Gtk.TextView || focus_widget is Gtk.Editable))
                Idle.add (() => { focus_input (); return Source.REMOVE; });
        });
    }

    private void focus_input ()
    {
        if (_buttons.mode == ButtonMode.CONVERSION)
            converter.grab_focus ();
        else
            _display.grab_focus ();
    }

    private void clear_cb ()
    {
        history.clear ();
        clear_history_tape ();
    }

    private void mode_changed_cb ()
    {
        var conversion = _buttons.mode == ButtonMode.CONVERSION;
        mode_group.active_name = conversion ? "conversion" : "advanced";

        update_keypad ();
        converter.set_visible (conversion);
        display_box.set_visible (!conversion);
        ((SimpleAction) lookup_action ("copy")).set_enabled (!conversion);
        ((SimpleAction) lookup_action ("clear")).set_enabled (!conversion);

        Idle.add (() => { focus_input (); return Source.REMOVE; });
    }

    private void update_keypad ()
    {
        var shown = settings.get_boolean ("show-keypad") && keypad_fits;
        _buttons.visible = shown;
        keypad_action.set_state (shown);
    }

    /* Hiding just clears the setting. Showing in a too-low window also asks to grow it to fit;
       if the window can't grow (tiled, maximized), the keypad comes back once there is room. */
    private void toggle_keypad_cb ()
    {
        if (keypad_action.state.get_boolean ())
        {
            settings.set_boolean ("show-keypad", false);
            return;
        }
        settings.set_boolean ("show-keypad", true);
        if (keypad_fits)
            return;

        /* A raised minimum size makes the compositor grow a floating window; drop it once applied. */
        int min_width = width_request, min_height = height_request;
        width_request = int.max (get_width (), KEYPAD_WIDTH);
        height_request = _buttons.compact ? PORTRAIT_HEIGHT : LANDSCAPE_HEIGHT;
        Timeout.add (300, () => {
            width_request = min_width;
            height_request = min_height;
            if (!keypad_fits)
                toast_overlay.add_toast (new Adw.Toast (_("Enlarge the window to show the keys")));
            return Source.REMOVE;
        });
    }

    private void toggle_mode_cb ()
    {
        buttons.mode = buttons.mode == ButtonMode.CONVERSION ? ButtonMode.ADVANCED : ButtonMode.CONVERSION;
    }

    protected bool key_press_cb (Gtk.EventControllerKey controller, uint keyval, uint keycode, Gdk.ModifierType state)
    {
        if (keyval == Gdk.Key.Shift_L || keyval == Gdk.Key.Shift_R)
            buttons.inverse = true;

        return false;
    }

    protected void key_release_cb (Gtk.EventControllerKey controller, uint keyval, uint keycode, Gdk.ModifierType state)
    {
        if (keyval == Gdk.Key.Shift_L || keyval == Gdk.Key.Shift_R)
            buttons.inverse = false;
    }

    private void copy_cb ()
    {
        equation.copy ();
    }

    private void paste_cb ()
    {
        if (buttons.mode != ButtonMode.CONVERSION)
            equation.paste ();
        else
            converter.paste ();
    }

    private void undo_cb ()
    {
        if (buttons.mode != ButtonMode.CONVERSION)
            equation.undo ();
    }

    private void redo_cb ()
    {
        if (buttons.mode != ButtonMode.CONVERSION)
            equation.redo ();
    }

    private void arr_key_pressed_cb (uint keyval)
    {
        switch (keyval)
        {
        case Gdk.Key.Left:
            previous_in_history ();
            break;
        case Gdk.Key.Right:
            next_in_history ();
            break;
        }
    }

    private void eq_changed_cb ()
    {
        forked_row_index = history.current + 1;
        saved_eq = null;
    }

    private void previous_in_history ()
    {
        var entry = history.get_entry_at (forked_row_index - 1);
        if (entry == null)
        {
            _display.keynav_failed (Gtk.DirectionType.UP);
            return;
        }
        else if (saved_eq == null)
        {
            Gtk.TextIter start, end;
            if (!equation.get_selection_bounds (out start, out end))
                equation.get_bounds (out start, out end);

            saved_eq = equation.get_text (start, end, false);
        }
        forked_row_index--;
        set_display_text (entry.equation_label.get_text ());
    }

    private void next_in_history ()
    {
        var entry = history.get_entry_at (forked_row_index + 1);
        if (entry == null)
        {
            if (saved_eq != null)
            {
                set_display_text (saved_eq);
                eq_changed_cb ();
            } else _display.keynav_failed (Gtk.DirectionType.DOWN);
            return;
        }
        set_display_text (entry.equation_label.get_text ());
        forked_row_index++;
    }

    private void set_display_text (string text)
    {
        SignalHandler.block (_display.equation, changed_handler);
        _display.display_text (text);
        SignalHandler.unblock (_display.equation, changed_handler);
    }

    public void update_history (string answer, Number number, int number_base, uint representation_base)
    {
        /* Recieves signal emitted by a MathEquation object for updating history-view */
        history.insert_entry (answer, number, number_base, representation_base); /* Sends current equation and answer for updating History-View */
    }

    private void show_preferences_cb ()
    {
        if (preferences_dialog == null)
            preferences_dialog = new MathPreferencesDialog (equation);
        preferences_dialog.pop_subpage ();
        preferences_dialog.get_visible_page ().scroll_to_top ();
        preferences_dialog.present (this);
    }


    private bool on_close_request ()
    {
        save_history_tape ();
        return false; /* false = let the window close normally */
    }

    /* Walk HistoryView entries and serialise to GSettings a(ss). */
    private void save_history_tape ()
    {
        var settings = new Settings (SCHEMA_ID);
        var builder = new VariantBuilder (new VariantType ("a(ss)"));

        int i = 0;
        HistoryEntry? entry;
        while ((entry = history.get_entry_at (i)) != null)
        {
            builder.add ("(ss)",
                         entry.equation_label.get_text (),
                         entry.answer_label.get_text ());
            i++;
        }

        settings.set_value ("history-tape", builder.end ());
        Settings.sync ();
    }

    private void clear_history_tape ()
    {
        var settings = new Settings (SCHEMA_ID);
        var builder = new VariantBuilder (new VariantType ("a(ss)"));

        settings.set_value ("history-tape", builder.end ());
        Settings.sync ();
    }

    /* Read GSettings and replay each (equation, answer) pair back into
     * the history view via HistoryEntry.from_saved_strings(). */
    private void restore_history_tape ()
    {
        var settings = new Settings (SCHEMA_ID);
        var tape = settings.get_value ("history-tape");

        if (tape.n_children () == 0)
            return;

        var iter = tape.iterator ();
        Variant? pair;
        while ((pair = iter.next_value ()) != null)
        {
            string eq, ans;
            pair.get ("(ss)", out eq, out ans);
            history.load_entry (eq, ans);
        }
    }
}
