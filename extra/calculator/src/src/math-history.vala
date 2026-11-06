/*
 * Copyright (C) 2014 ELITA ASTRID ANGELINA LOBO
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later
 * version. See http://www.gnu.org/copyleft/gpl.html the full text of the
 * license.
*/

[GtkTemplate (ui = "/org/gnome/calculator/history-view.ui")]
public class HistoryView : Adw.Bin
{
    string? last_equation = null;

    [GtkChild]
    unowned Gtk.ListBox listbox;

    private Serializer serializer;
    private int _rows = 0;
    private int _current = 0;
    public int rows { get { return _rows; } }
    public int current { get { return _current; } set { _current = value.clamp (0, _rows); } }
    public signal void answer_clicked (string ans);
    public signal void equation_clicked (string equation);
    public signal void row_added ();

    /* Very narrow window: answers go under their equations. */
    private bool _slim = false;
    public bool slim
    {
        get { return _slim; }
        set
        {
            _slim = value;
            for (var i = 0; i < _rows; i++)
                ((HistoryEntry) listbox.get_row_at_index (i)).set_slim (value);
        }
    }

    public HistoryEntry? get_entry_at (int index)
    {
        if (index >= 0 && index < rows)
            return (HistoryEntry?) listbox.get_row_at_index (index);
        return null;
    }

    [GtkCallback]
    public void scroll_bottom ()
    {
        var adjustment = listbox.get_adjustment ();
        // TODO make this dynamic, do not hardcode listbox_height_request/number_of_rows
        int width, height;
        get_size_request (out width, out height);
        adjustment.page_size = height / 3;
        adjustment.set_value (adjustment.get_upper () - adjustment.get_page_size ());
    }

    private void append_entry (HistoryEntry entry, string equation)
    {
        listbox.insert (entry, -1);
        entry.set_slim (_slim);

        entry.answer_clicked.connect ((ans) => { this.answer_clicked (ans); });
        entry.equation_clicked.connect ((eq) => { this.equation_clicked (eq); });

        last_equation = equation;
        _rows++;
        current = rows - 1;
        row_added ();
    }

    public void insert_entry (string equation, Number answer, int number_base, uint representation_base)
    {
        if (last_equation == equation)
            return;

        append_entry (new HistoryEntry (equation, answer, serializer), equation);
    }

    public void load_entry (string equation, string answer)
    {
        append_entry (new HistoryEntry.from_saved_strings (equation, answer), equation);
    }

    public void clear ()
    {
        last_equation = null;
        _rows = 0;
        _current = 0;
        for (Gtk.Widget? child = listbox.get_row_at_index (0); child != null; child = listbox.get_row_at_index (0))
        {
            listbox.remove (child);
        }
    }

    public void set_serializer (Serializer serializer)
    {
        this.serializer = serializer;
        for (int i = 0; i < _rows; i++) {
            HistoryEntry child = listbox.get_row_at_index (i) as HistoryEntry;
            child.redisplay (serializer);
        }
    }
}

[GtkTemplate (ui = "/org/gnome/calculator/history-entry.ui")]
public class HistoryEntry : Gtk.ListBoxRow
{
    [GtkChild]
    public unowned Gtk.Label equation_label;
    [GtkChild]
    public unowned Gtk.Label answer_label;
    [GtkChild]
    public unowned Gtk.Grid grid;
    [GtkChild]
    private unowned Gtk.Label exact_label;
    [GtkChild]
    private unowned Gtk.Label equation_symbol;

    private Number? number = null;

    public signal void answer_clicked (string ans);
    public signal void equation_clicked (string equation);

    /* Wide: equation = answer on one row (exact form below the answer). Slim: everything stacked. */
    public void set_slim (bool slim)
    {
        place (equation_label, 0, 0, slim ? 7 : 4);
        place (answer_label, slim ? 0 : 5, slim ? 1 : 0, slim ? 7 : 2);
        place (exact_label, slim ? 0 : 4, slim ? 2 : 1, slim ? 7 : 3);
        equation_symbol.visible = !slim;
        grid.margin_start = slim ? 6 : 12;
        grid.margin_end = slim ? 6 : 16;
        answer_label.ellipsize = slim ? Pango.EllipsizeMode.NONE : Pango.EllipsizeMode.END;
        answer_label.wrap = slim;
        answer_label.wrap_mode = Pango.WrapMode.CHAR;
    }

    private void place (Gtk.Widget w, int column, int row, int span)
    {
        var lc = (Gtk.GridLayoutChild) grid.layout_manager.get_layout_child (w);
        lc.column = column;
        lc.row = row;
        lc.column_span = span;
    }

    public HistoryEntry (string equation, Number answer, Serializer serializer)
    {
        this.number = answer;
        grid.set_direction (Gtk.TextDirection.LTR);
        equation_label.set_direction (Gtk.TextDirection.LTR);
        answer_label.set_direction (Gtk.TextDirection.LTR);
        equation_label.set_text (equation);
        equation_label.set_tooltip_text ("\u200E" + equation);
        redisplay (serializer);
    }

    public HistoryEntry.from_saved_strings (string equation, string answer)
    {
        grid.set_direction (Gtk.TextDirection.LTR);
        equation_label.set_direction (Gtk.TextDirection.LTR);
        answer_label.set_direction (Gtk.TextDirection.LTR);

        equation_label.set_text (equation);
        equation_label.set_tooltip_text ("\u200E" + equation);
        answer_label.set_text (answer);
        answer_label.set_tooltip_text ("\u200E" + answer);
    }

    public void redisplay (Serializer serializer)
    {
        /* Restored rows are stored display strings. Do not recalculate them
         * from a Number, because they intentionally do not have one. */
        if (number == null)
            return;

        var answer = serializer.to_string (number);
        answer_label.set_tooltip_text ("\u200E" + answer);
        answer_label.set_text (answer);
        var exact = ExactForm.find (number);
        exact_label.label = exact ?? "";
        exact_label.visible = exact != null;
    }

    [GtkCallback]
    public void answer_clicked_cb (Gtk.GestureClick gesture, int n_press, double x, double y)
    {
        var answer = answer_label.get_text ();
        if (answer != null)
            answer_clicked (answer);
    }

    [GtkCallback]
    private void equation_clicked_cb (Gtk.GestureClick gesture, int n_press, double x, double y)
    {
        var equation = equation_label.get_text ();
        if (equation != null)
            equation_clicked (equation);
    }
}
