/*
 * Copyright (C) 2008-2012 Robert Ancell
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later
 * version. See http://www.gnu.org/copyleft/gpl.html the full text of the
 * license.
 */

/* Google Calculator–style keypad (Omarchy fork). */
[GtkTemplate (ui = "/org/gnome/calculator/buttons-advanced.ui")]
public class AdvancedButtonPanel : Adw.Bin
{
    private MathEquation equation;

    [GtkChild]
    private unowned Gtk.Widget buttons_grid;
    [GtkChild]
    private unowned Gtk.Button calc_numeric_point_button;
    [GtkChild]
    private unowned Gtk.ToggleButton calc_inverse_modifier_button;
    [GtkChild]
    private unowned Gtk.Button calc_angle_units_button;
    [GtkChild]
    private unowned Gtk.Label rad_label;
    [GtkChild]
    private unowned Gtk.Label deg_label;

    /* Landscape (8×4) cell of each button, and its layout child for re-gridding. */
    private Gtk.GridLayoutChild[] cells = {};
    private int[] land_col = {};
    private int[] land_row = {};
    /* Function-key landscape index (row*3 + col) → portrait index (row*4 + col). */
    private const int[] FN_PORTRAIT = {0, 1, 2, 3, 4, 7, 8, 5, 9, 11, 6, 10};

    private SimpleActionGroup action_group = new SimpleActionGroup ();
    private const ActionEntry[] action_entries = {
        {"set-angle-units", on_set_angle_units},
    };

    public AdvancedButtonPanel (MathButtons buttons)
    {
        equation = buttons.equation;
        action_group.add_action_entries (action_entries, this);
        insert_action_group ("cal", action_group);
        add_css_class ("math-buttons");
        buttons_grid.set_direction (Gtk.TextDirection.LTR);
        calc_numeric_point_button.set_label (equation.serializer.get_radix ().to_string ());

        buttons.bind_property ("inverse", calc_inverse_modifier_button, "active", BindingFlags.BIDIRECTIONAL | BindingFlags.SYNC_CREATE);
        equation.notify["angle-units"].connect (update_angle_units_button);
        update_angle_units_button ();

        var grid = (Gtk.Grid) buttons_grid;
        for (var w = grid.get_first_child (); w != null; w = w.get_next_sibling ())
        {
            var lc = (Gtk.GridLayoutChild) grid.layout_manager.get_layout_child (w);
            cells += lc;
            land_col += lc.column;
            land_row += lc.row;
        }
        buttons.notify["compact"].connect (() => set_compact (buttons.compact));
        set_compact (buttons.compact);
    }

    /* Narrow window: portrait 4×8 keypad — functions on top, then AC ( ) % ÷, digits with operators. */
    private void set_compact (bool compact)
    {
        for (var i = 0; i < cells.length; i++)
        {
            int c = land_col[i], r = land_row[i];
            if (compact)
            {
                if (c <= 2) { var p = FN_PORTRAIT[r * 3 + c]; c = p % 4; r = p / 4; }
                else if (c <= 5) { c -= 3; r += 4; }
                else if (c == 6) { c = r; r = 3; }
                else { c = 3; r += 4; }
            }
            cells[i].column = c;
            cells[i].row = r;
        }
        if (compact)
            buttons_grid.add_css_class ("compact");
        else
            buttons_grid.remove_css_class ("compact");
    }

    /* Rad ⇄ Deg, like Google Calculator. */
    private void on_set_angle_units ()
    {
        equation.angle_units = equation.angle_units == AngleUnit.DEGREES ? AngleUnit.RADIANS : AngleUnit.DEGREES;
    }

    /* Google-style "Rad  Deg": the active unit is highlighted, the other dimmed. */
    private void update_angle_units_button ()
    {
        var deg = equation.angle_units == AngleUnit.DEGREES;
        (deg ? deg_label : rad_label).add_css_class ("active");
        (deg ? rad_label : deg_label).remove_css_class ("active");
        calc_angle_units_button.tooltip_text = deg ? _("Degrees — click for radians") : _("Radians — click for degrees");
    }
}
