/* Omarchy fork: exact-form recognition tests. */
private int failures = 0;

private void check (string expr, string? expected, AngleUnit unit = AngleUnit.RADIANS)
{
    var e = new Equation (expr);
    e.base = 10;
    e.wordlen = 32;
    e.angle_units = unit;
    ErrorCode error;
    string? token;
    uint rep;
    var x = e.parse (out rep, out error, out token);
    if (x == null)
    {
        stdout.printf ("*FAIL: %s did not parse (%s)\n", expr, mp_error_code_to_string (error));
        failures++;
        return;
    }
    var got = ExactForm.find (x);
    if (got != expected)
    {
        stdout.printf ("*FAIL: %s -> %s, expected %s\n", expr, got ?? "null", expected ?? "null");
        failures++;
    }
}

public int main (string[] args)
{
    Intl.setlocale (LocaleCategory.ALL, "C");
    check ("26/58", "13/29");
    check ("1/3", "1/3");
    check ("−5/10", "−1/2");
    check ("0.1+0.2", "3/10");
    check ("0.75", "3/4");
    check ("√12", "2√3");
    check ("12^(1/2)", "2√3");
    check ("√20÷√10", "√2");
    check ("1/√2", "√2/2");
    check ("−3√8", "−6√2");
    check ("√(3/4)", "√3/2");
    check ("∛16", "2∛2");
    check ("4", null);
    check ("√16", null);
    check ("√10", "√10");
    check ("π", "π");
    check ("2π", "2π");
    check ("−π/2", "−π/2");
    check ("arcsin(1/2)", "π/6");
    check ("arccos(−1/2)", "2π/3");
    check ("arctan(1)", "π/4");
    check ("arccos(−1)", "π");
    check ("5π/6", "5π/6");
    check ("arcsin(1/2)", null, AngleUnit.DEGREES);   /* 30 */
    check ("π²", null);
    check ("e", null);
    check ("sin(1)", null);
    check ("ln(2)", null);
    check ("arcsin(1)×2/π", null);
    check ("sin(30)", "1/2", AngleUnit.DEGREES);
    check ("arcsin(0.5)", "π/6");
    check ("arsinh(0)+1/7", "1/7");
    check ("50+10%", null);   /* 55 */
    check ("10%", "1/10");
    stdout.printf ("%s\n", failures == 0 ? "exact-form: all passed" : "exact-form: %d failed".printf (failures));
    return failures == 0 ? 0 : 1;
}
