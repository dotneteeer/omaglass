/*
 * Exact-form recognition (Omarchy fork).
 *
 * Given a high-precision result, find a short exact representation:
 *   rational  p/q          (26/58 -> 13/29)
 *   surd      a√m/b        (√12 -> 2√3, 1/√2 -> √2/2)
 *   cube surd a∛m/b        (∛16 -> 2∛2)
 *   π multiple pπ/q        (arcsin(1/2) -> π/6)
 * Recognition works on the value itself, so it covers any expression.
 * Matches are accepted only when they agree to ~half the MPFR precision,
 * which rules out coincidences.
 */

namespace ExactForm
{
    private const int64 MAX_DEN = 1000000;
    private const int64 MAX_RADICAND = 1000000000000; /* keeps factoring at ≤1e6 steps */

    private int64 gcd (int64 a, int64 b)
    {
        a = a.abs ();
        b = b.abs ();
        while (b != 0)
        {
            var t = a % b;
            a = b;
            b = t;
        }
        return a;
    }

    private Number tolerance (Number x)
    {
        var tol = new Number.integer (2).xpowy_integer (-(int64) (Number.precision / 2));
        var ax = x.abs ();
        return ax.compare (new Number.integer (1)) > 0 ? tol.multiply (ax) : tol;
    }

    /* Best rational p/q (q ≤ MAX_DEN) equal to x within tolerance. */
    private bool to_rational (Number x, out int64 p, out int64 q)
    {
        p = 0;
        q = 1;
        if (x.abs ().compare (new Number.integer (MAX_RADICAND)) > 0)
            return false;

        var tol = tolerance (x);
        int64 p0 = 0, q0 = 1, p1 = 1, q1 = 0;
        var y = x;
        for (var i = 0; i < 64; i++)
        {
            var a_num = y.floor ();
            var a = a_num.to_integer ();
            var p2 = a * p1 + p0;
            var q2 = a * q1 + q0;
            if (q2 > MAX_DEN || q2 <= 0)
                return false;
            p0 = p1; q0 = q1; p1 = p2; q1 = q2;

            if (x.subtract (new Number.fraction (p1, q1)).abs ().compare (tol) <= 0)
            {
                p = p1;
                q = q1;
                return true;
            }
            var frac = y.subtract (a_num);
            if (frac.is_zero ())
                return false;
            y = frac.reciprocal ();
        }
        return false;
    }

    /* n = k^r · m with m free of r-th powers. */
    private void extract_power (int64 n, int r, out int64 k, out int64 m)
    {
        k = 1;
        m = n;
        for (int64 i = 2; ; i++)
        {
            int64 ir = r == 2 ? i * i : i * i * i;
            if (ir > m)
                break;
            while (m % ir == 0)
            {
                m /= ir;
                k *= i;
            }
        }
    }

    private string format_fraction (int64 p, int64 q)
    {
        var sign = p < 0 ? "−" : "";
        return q == 1 ? "%s%lld".printf (sign, p.abs ()) : "%s%lld/%lld".printf (sign, p.abs (), q);
    }

    /* sign · (a/b) · root(m) */
    private string format_surd (bool negative, int64 a, int64 b, int64 m, string root)
    {
        var g = gcd (a, b);
        a /= g;
        b /= g;
        var s = (negative ? "−" : "") + (a == 1 ? "" : a.to_string ()) + root + m.to_string ();
        return b == 1 ? s : s + "/" + b.to_string ();
    }

    /* Returns null when there is no exact form worth showing (integers, transcendental values). */
    public string? find (Number? x)
    {
        if (x == null || x.is_complex () || !x.is_finite () || x.is_zero () || x.is_integer ())
            return null;

        int64 p, q;
        if (to_rational (x, out p, out q))
            return q == 1 ? null : format_fraction (p, q);

        /* x/π = p/q  →  pπ/q */
        if (to_rational (x.divide (new Number.pi ()), out p, out q) && q <= 1000)
        {
            var sign = p < 0 ? "−" : "";
            var s = sign + (p.abs () == 1 ? "" : p.abs ().to_string ()) + "π";
            return q == 1 ? s : s + "/" + q.to_string ();
        }

        var negative = x.is_negative ();
        var ax = x.abs ();

        /* x² = p/q  →  x = √(p·q)/q */
        if (to_rational (ax.multiply (ax), out p, out q) && p > 0 && p <= MAX_RADICAND / q)
        {
            int64 k, m;
            extract_power (p * q, 2, out k, out m);
            if (m > 1)
                return format_surd (negative, k, q, m, "√");
        }

        /* x³ = p/q  →  x = ∛(p·q²)/q */
        if (to_rational (ax.xpowy_integer (3), out p, out q) && p > 0 && q <= 10000 && p <= MAX_RADICAND / (q * q))
        {
            int64 k, m;
            extract_power (p * q * q, 3, out k, out m);
            if (m > 1)
                return format_surd (negative, k, q, m, "∛");
        }

        return null;
    }
}
