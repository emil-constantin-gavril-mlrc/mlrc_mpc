# State-Space MPC Implementation Issues

## Scope

This document concerns the current state-space MPC implementation under `src/`, with
the emphasis on constrained control:

- `src/helpers/runMPCStudy.m`
- `src/helpers/simulateAndPlotMPC.m`
- `src/helpers/simulateAndPlotMPC_QP.m`
- `src/helpers/solveReferenceSchedule.m`
- `src/main.m`
- `src/laboratory/laboratory_ss.json`
- `src/project/project_ss.json`

The input-output implementation is outside the scope of this document.

## Summary

The main constrained-MPC problem is a **coordinate-system mismatch**:

1. The MPC cost is solved using deviations from a steady-state target:
   `x - x_inf` and `U - U_inf`.
2. The constraints are built as if the QP decision variable were the absolute
   control-input sequence `U`.
3. The first QP component is then added to `u_inf` and applied to the plant.

Consequently, the QP constrains a variable with the numerical meaning of a
correction, while the physical actuator receives the sum of that correction and
the equilibrium input.

There are two valid ways to resolve this:

- **Shifted-variable approach:** keep the QP decision as
  `Delta U = U - U_inf`, and translate the constraint bounds into deviation
  coordinates.
- **Absolute-variable approach:** make the QP decision the actual predicted input
  sequence `U`, and make the QP objective agree with this choice. In that approach,
  the existing documentation-style constraint matrices and bounds can be kept.

The two approaches are mathematically equivalent if implemented consistently. They
must not be mixed.

---

## 1. Technical background

### 1.1 Plant and target equilibrium

The discrete-time plant is represented as

$$
x(k+1)=A_dx(k)+B_du(k),\qquad y(k)=C_dx(k).
$$

For a reference `r`, the implementation computes a steady-state target by solving

$$
\begin{bmatrix}
I-A_d & -B_d\\
C_d   & 0
\end{bmatrix}
\begin{bmatrix}
x_\infty\\
u_\infty
\end{bmatrix}
=
\begin{bmatrix}
0\\
r
\end{bmatrix}.
$$

This is implemented in `solveReferenceSchedule.m`. A valid solution satisfies

$$
x_\infty=A_dx_\infty+B_du_\infty,
\qquad
C_dx_\infty=r.
$$

This equilibrium is a property of the supplied model and reference. If
`u_inf` lies outside the allowed actuator interval, or `C*x_inf` cannot be
realized under the imposed bounds, the reference is not physically feasible.
Changing coordinates cannot make such a reference feasible.

### 1.2 Prediction model

For a control horizon $N$, the implementation forms

$$
X=\Phi x+\Gamma U,
$$

where

$$
X=
\begin{bmatrix}
x_1\\x_2\\\vdots\\x_N
\end{bmatrix},
\qquad
U=
\begin{bmatrix}
u_0\\u_1\\\vdots\\u_{N-1}
\end{bmatrix}.
$$

This is the prediction structure described by the laboratory documentation. In
absolute coordinates, the prediction is for the actual plant state and actual
input.

The existing `phi` and `gamma` in `buildMpcMatrices` have this absolute-coordinate
meaning.

### 1.3 MPC cost

The finite-horizon cost is represented in condensed form as

$$
V(x,U)
=
\frac{1}{2}U^TGU+U^TFx+\text{terms independent of }U.
$$

The generated matrices are

$$
G=2\left(\Psi+\Gamma^T\Omega\Gamma\right),
\qquad
F=2\Gamma^T\Omega\Phi.
$$

Here:

- `omega` stacks `Q` for the intermediate predicted states and `P` for the
  terminal state.
- `psi` stacks `R` over all predicted inputs.
- Terms that do not depend on the optimization vector do not affect the
  minimizer.

For an unconstrained tracking problem, the implementation minimizes the shifted
cost

$$
V_\Delta
=
\frac{1}{2}\Delta U^TG\Delta U
+\Delta U^TF\Delta x,
$$

where

$$
\Delta x=x-x_\infty,
\qquad
\Delta U=U-U_\infty.
$$

For one input and a horizon $N$,

$$
U_\infty=
\begin{bmatrix}
u_\infty\\u_\infty\\\vdots\\u_\infty
\end{bmatrix}.
$$

For multiple inputs, the $m$-element equilibrium vector is repeated for each
prediction step.

The unconstrained optimum is

$$
\Delta U^\star=-G^{-1}F\Delta x,
$$

and therefore

$$
U^\star=U_\infty-G^{-1}F(x-x_\infty).
$$

The unconstrained simulator implements the first component of this result:

```matlab
uPred = u_inf + KMPC * (x - x_inf);
u = uPred(1);
```

with

```matlab
KMPC = -(G \ F);
```

This behavior is correct for reference tracking in deviation coordinates.

### 1.4 Constraint form in the laboratory documentation

The documentation defines constraints in terms of actual states and actual
inputs:

$$
M_ix_i+E_iu_i\le b_i,\qquad i=0,\ldots,N-1,
$$

$$
M_Nx_N\le b_N.
$$

For the implemented input and output bounds,

$$
u_{\min}\le u_i\le u_{\max},
\qquad
y_{\min}\le y_i\le y_{\max},
$$

a single nonterminal constraint block is

$$
M_0=
\begin{bmatrix}
0\\
0\\
-C_d\\
C_d
\end{bmatrix},
\quad
E_0=
\begin{bmatrix}
-I\\
I\\
0\\
0
\end{bmatrix},
\quad
b_0=
\begin{bmatrix}
-u_{\min}\\
u_{\max}\\
-y_{\min}\\
y_{\max}
\end{bmatrix}.
$$

This is exactly the convention represented by:

```matlab
M0 = [zeros(m, nx); zeros(m, nx); -Cd; Cd];
E0 = [-eye(m); eye(m); zeros(2 * ny, m)];
b0 = [-u_min; u_max; -y_min; y_max];
```

The first two rows describe the input. The final two rows describe the controlled
output because $y_i=C_dx_i$.

Stacking all constraints gives

$$
\Delta x+\Upsilon X+\mathcal{E}U\le c.
$$

Substitution of $X=\Phi x+\Gamma U$ gives

$$
JU\le c+Wx,
$$

where

$$
J=\Upsilon\Gamma+\mathcal{E},
\qquad
W=-\Delta-\Upsilon\Phi.
$$

The existing code constructs these matrices correctly for the
**documentation's absolute variables**.

In this document, `Delta` refers to the matrix that multiplies the current state
in the stacked-constraint formulation. It must not be confused with the notation
`\Delta x = x - x_inf` used for state deviation.

### 1.5 `quadprog` interface

MATLAB's `quadprog` uses the form

$$
\min_z \frac{1}{2}z^THz+f^Tz
\quad\text{subject to}\quad
Az\le b.
$$

The current constrained call has this structure:

```matlab
[Uopt, ~, exitflag] = quadprog( ...
    G, f, ...
    Jqp, bqp, ...
    [], [], [], [], [], options);
```

Therefore, all of the following must use the same meaning for `Uopt`:

1. `H`/`G` and `f`,
2. the left-hand constraint matrix `Jqp`,
3. the right-hand constraint vector `bqp`,
4. the simulation statement that applies `Uopt(1)`.

It is invalid to use `Uopt` as an absolute input for the constraints but as a
deviation for the simulation, or vice versa.

---

## 2. The exact bug in the current implementation

At each sample, `simulateAndPlotMPC_QP.m` evaluates:

```matlab
[Uopt, ~, exitflag] = quadprog( ...
    G, F * (x - x_inf), ...
    Jqp, cvec + W * (x - x_inf), ...
    [], [], [], [], [], options);
```

Then it applies:

```matlab
u = Uopt(1) + u_inf;
```

These statements assign `Uopt` three different implicit meanings:

### Cost function

The linear term

```matlab
F * (x - x_inf)
```

makes `Uopt` the deviation sequence $\Delta U=U-U_\infty$.

### Constraints

The right-hand side

```matlab
cvec + W * (x - x_inf)
```

does **not** fully translate the original physical constraints. The state
deviation is passed to `W`, but `cvec` continues to contain absolute bounds such
as:

```matlab
[-u_min; u_max; -y_min; y_max].
```

The constraints consequently enforce

$$
J\Delta U
\le
c_{\text{absolute}}
+W\Delta x.
$$

In the input rows, this is approximately

$$
u_{\min}\le \Delta u_i\le u_{\max},
$$

not

$$
u_{\min}\le u_i\le u_{\max}.
$$

### Plant simulation

Finally,

```matlab
u = Uopt(1) + u_inf;
```

treats `Uopt` as a deviation and applies the physical input
$u=u_\infty+\Delta u$.

The resulting input can violate an actuator limit even though the QP reports a
successful solution.

For example, if

$$
u_\infty=113.65,\qquad -150\le u\le150,
$$

the current QP may permit a correction as large as $150$, after which the
applied command becomes

$$
u=113.65+150=263.65.
$$

This is not a QP-solver failure. It is a mismatch between the variable used by
the constraint rows and the variable applied to the plant.

---

## 3. Why the unconstrained and constrained commands can differ

When no constraint is active, a constrained MPC must recover the unconstrained
MPC command, except for solver tolerances.

For the shifted formulation, the correct unconstrained first input is

$$
u_0^\star
=
u_\infty+
\left[-G^{-1}F(x-x_\infty)\right]_0.
$$

This is the command produced by `simulateAndPlotMPC.m`.

The current constrained QP has the same unconstrained cost, so without an active
constraint it can also produce the same correction. A difference becomes visible
when the controller reaches a constraint:

- the constrained controller wants to limit the physical input, but
- it instead limits the correction.

The 2-state DC-motor model can therefore expose the same bug:

- If the equilibrium input is zero, the absolute input and the correction are
  identical and the bug is hidden.
- If the equilibrium input is nonzero, the constraints can be shifted.
- The effect is larger when the requested reference requires a larger
  equilibrium input or when the physical limits are tight.

This explains why two students can have superficially similar code and only one
appears to satisfy the reported input limits, depending on the reference,
initial condition, and actuator bounds.

---

## 4. Approach A: shifted variables

### 4.1 Definition

Keep the optimization variables as deviations:

$$
\Delta x=x-x_\infty,
\qquad
\Delta U=U-U_\infty,
$$

$$
\Delta X=X-X_\infty.
$$

At equilibrium, the stacked predicted states are $X_\infty$, with $x_\infty$
repeated over all $N$ stages.

The QP cost is then already in the form currently used:

$$
\min_{\Delta U}
\frac{1}{2}\Delta U^TG\Delta U
+
\Delta U^TF\Delta x.
$$

### 4.2 Constraint transformation

Start from the absolute constraint

$$
\Delta x+ \Upsilon X+\mathcal{E}U\le c.
$$

Substitute

$$
x=x_\infty+\Delta x,\qquad
X=X_\infty+\Delta X,\qquad
U=U_\infty+\Delta U.
$$

Then

$$
\Delta \, x_\infty+
\Upsilon X_\infty+
\mathcal{E}U_\infty+
\Delta \,\Delta x+
\Upsilon\Delta X+
\mathcal{E}\Delta U
\le c.
$$

Therefore, the translated stacked RHS is

$$
c_\Delta
=
c-\Delta x_\infty-\Upsilon X_\infty-\mathcal{E}U_\infty.
$$

Here `Delta` without the math-delta prefix is the stacked matrix used by the
course derivation.

After substituting

$$
\Delta X=\Phi\Delta x+\Gamma\Delta U,
$$

the QP constraints become

$$
J\Delta U
\le
c_\Delta+W\Delta x,
$$

with the same

$$
J=\Upsilon\Gamma+\mathcal{E},
\qquad
W=-\Delta-\Upsilon\Phi
$$

as the absolute formulation.

### 4.3 Single-block implementation

For a constant equilibrium over the prediction horizon, the translated
nonterminal block is

$$
b_{0,\Delta}
=
\begin{bmatrix}
u_\infty-u_{\min}\\
u_{\max}-u_\infty\\
C_dx_\infty-y_{\min}\\
y_{\max}-C_dx_\infty
\end{bmatrix}.
$$

Since $C_dx_\infty=r$, the last two rows can also be written:

$$
\begin{bmatrix}
r-y_{\min}\\
y_{\max}-r
\end{bmatrix}.
$$

In MATLAB, the block is

```matlab
b0 = [ ...
    u_inf - u_min;
    u_max - u_inf;
    Cd*x_inf - y_min;
    y_max - Cd*x_inf
];
```

or, for a single controlled output and an exact target:

```matlab
b0 = [ ...
    u_inf - u_min;
    u_max - u_inf;
    refValue - y_min;
    y_max - refValue
];
```

The full stacked `cvec` must then be formed using this translated block for the
appropriate $x_\infty,u_\infty$.

### 4.4 QP call and plant update

The QP remains a deviation optimization:

```matlab
dx = x - x_inf;

[DeltaUopt, ~, exitflag] = quadprog( ...
    G, F*dx, ...
    Jqp, cvec_delta + W*dx, ...
    [], [], [], [], [], options);

u = DeltaUopt(1) + u_inf;
```

The important point is that **both** the optimization cost and the constraint
RHS use deviations.

### 4.5 Scheduled references

The shifted `cvec` depends on the active target. If

```text
x_inf_1, u_inf_1, r_1
x_inf_2, u_inf_2, r_2
```

are different, a single fixed shifted RHS is generally wrong.

At each sample, the code must select the active `refIdx` and the corresponding:

```text
xInfSchedule{refIdx}
uInfSchedule{refIdx}
cvecDeltaSchedule{refIdx}
```

One possible structure is to precompute a cell array:

```matlab
cvecDeltaSchedule = buildShiftedConstraintRhs( ... );
```

and use:

```matlab
cvecCurrent = cvecDeltaSchedule{refIdx};
```

Strictly, a full MPC prediction should also account for a reference change that
will occur inside the current prediction horizon. The existing code assumes a
constant active reference/equilibrium over the entire horizon. If a reference
step occurs during that horizon, per-stage future blocks would be required.
That is a separate scheduling refinement.

### 4.6 Advantages and disadvantages

Advantages:

- It matches the existing unconstrained tracking code.
- It naturally expresses the tracking cost around a nonzero target.
- It requires only a translated RHS, not a new QP linear term.

Disadvantages:

- The constraint RHS depends on `x_inf` and `u_inf`.
- The RHS must be rebuilt or selected whenever the active reference changes.
- A future reference transition inside the horizon needs per-stage bounds.
- It is easy to plot `DeltaUopt(1)` and mistakenly interpret it as physical
  input.

---

## 5. Approach B: absolute variables

This is the minimal approach most directly aligned with the variable definitions
and constraint construction in the laboratory documentation.

### 5.1 Definition

Define the QP decision vector as the actual future control sequence:

$$
U=
\begin{bmatrix}
u_0\\u_1\\\vdots\\u_{N-1}
\end{bmatrix}.
$$

The existing physical constraints remain:

$$
JU\le c+Wx.
$$

### 5.2 Convert the shifted cost to an absolute QP

The tracking objective is

$$
\frac{1}{2}(U-U_\infty)^TG(U-U_\infty)
+
(U-U_\infty)^TF(x-x_\infty).
$$

Expanding and retaining only terms that depend on $U$:

$$
\frac{1}{2}U^TGU
+
U^T
\left[
F(x-x_\infty)-GU_\infty
\right].
$$

Therefore, for `quadprog`:

$$
f
=F(x-x_\infty)-GU_\infty.
$$

This is equivalent to:

```matlab
f = F*x - F*x_inf - G*U_inf;
```

The equivalent unconstrained result is

$$
U^\star
=U_\infty-G^{-1}F(x-x_\infty),
$$

the same as the existing unconstrained controller.

### 5.3 MATLAB construction of `U_inf`

For a SISO system with $N$ predicted input moves:

```matlab
U_inf = repmat(u_inf(:), N, 1);
```

where `u_inf` is a scalar or a one-element column vector.

More generally, for `m` inputs:

```matlab
nDecisionVars = size(G, 1);
Nderived = nDecisionVars / numel(u_inf);

if Nderived ~= round(Nderived)
    error('The equilibrium input does not match the QP dimension.');
end

U_inf = repmat(u_inf(:), Nderived, 1);
```

The ordering must match the prediction vector ordering:

```text
u_0, u_1, ..., u_(N-1)
```

and each `u_i` is itself the full `m`-element input vector.

### 5.4 QP call and plant update

Replace the current shifted QP call with:

```matlab
U_inf = repmat(u_inf(:), size(G, 1) / numel(u_inf), 1);
f = F*x - F*x_inf - G*U_inf;

[Uopt, ~, exitflag] = quadprog( ...
    G, f, ...
    Jqp, cvec + W*x, ...
    [], [], [], [], [], options);

u = Uopt(1);
```

For a MIMO system, applying only `Uopt(1)` would need to become:

```matlab
u = Uopt(1:m);
```

where `m = size(Bd, 2)`.

There is no `+ u_inf` after the QP in this approach because `Uopt` already
contains absolute inputs.

Similarly, a plot labeled as the optimized/applied physical input should use:

```matlab
uOptHist(k) = Uopt(1);
```

It will equal the applied input when the current code is SISO. Plotting an
additional `Uopt - u_inf` trace can be useful, but it should be explicitly
labeled as the correction.

### 5.5 Constraint implementation

The existing:

```matlab
M0 = [zeros(m, nx); zeros(m, nx); -Cd; Cd];
E0 = [-eye(m); eye(m); zeros(2 * ny, m)];
b0 = [-u_min; u_max; -y_min; y_max];
```

can be retained without translating the bounds because the QP decision is now
the absolute input and `x` is the absolute current state:

```matlab
Jqp*Uopt <= cvec + W*x
```

The constraint RHS does not depend on the active equilibrium. The active
reference affects the QP cost through:

- `x_inf`,
- `u_inf`,
- `U_inf`.

It does not change the physical bounds.

### 5.6 Advantages and disadvantages

Advantages:

- It matches the laboratory document literally.
- The QP decision, constraints, applied plant input, and plotted physical input
  all use absolute coordinates.
- `cvec` remains a static set of physical bounds.
- It is the minimal change for the existing code because `phi`, `gamma`, `G`,
  `F`, `Jqp`, `cvec`, and `W` can remain in place.

Disadvantages:

- The `quadprog` linear term is less visually simple because it must include
  `-G*U_inf` and the reference-shift terms.
- A developer must remove the final `+ u_inf`; retaining it would apply the
  equilibrium offset twice.

---

## 6. Comparison of the two approaches

The following choices are equivalent mathematically, but each column must be used
as a complete system.

| Item | Shifted variables | Absolute variables |
|---|---|---|
| QP decision | `DeltaU` | `U` |
| Current state in RHS | `x - x_inf` | `x` |
| QP linear term | `F*(x - x_inf)` | `F*(x - x_inf) - G*U_inf` |
| Constraint form | `J*DeltaU <= c_delta + W*(x-x_inf)` | `J*U <= c + W*x` |
| Input RHS block | `[u_inf-u_min; u_max-u_inf; ...]` | `[-u_min; u_max; ...]` |
| Output RHS block | `[C*x_inf-y_min; y_max-C*x_inf]` | `[-y_min; y_max]` |
| Applied command | `u_inf + DeltaU(1)` | `U(1)` |
| Reference dependence in bounds | Yes | No |
| Aligned literally with course matrices | No, unless transformed | Yes |

It is particularly important not to use any of these mixed combinations:

### Invalid combination 1

```matlab
f = F*(x - x_inf);
bqp = cvec + W*x;
u = Uopt(1);
```

The optimizer minimizes a deviation cost but constrains and applies an absolute
variable.

### Invalid combination 2

```matlab
f = F*(x - x_inf);
bqp = cvec + W*(x - x_inf);
u = Uopt(1) + u_inf;
```

This is the current bug: the cost and applied command use deviations, but the
physical bounds remain absolute.

### Invalid combination 3

```matlab
f = F*(x - x_inf) - G*U_inf;
bqp = cvec_delta + W*(x - x_inf);
u = Uopt(1) + u_inf;
```

Both the cost and constraints have been converted once, but the application step
adds the equilibrium offset a second time.

---

## 7. Relationship to the current constraint-matrix construction

### 7.1 `Delta`, `Upsilon`, and `Epsilon`

The current function `buildConstraintMatrices` constructs:

```matlab
Delta = [M0; zeros(N*rM, cM)];
```

```matlab
Upsilon = [paddUps; blkdiag(M2, ..., M_N)];
```

```matlab
Epsilon = [blkdiag(E0, ..., E_(N-1)); paddEps];
```

This follows the course's stacked form:

$$
\Delta x+\Upsilon X+\mathcal{E}U\le c.
$$

The zero padding in `Delta` indicates that only the current state is affected
directly by that block. The predicted states appear in `Upsilon`, and the input
sequence appears in `Epsilon`.

For the absolute implementation, the variables entering this expression should
be:

- absolute current state `x`,
- absolute predicted state stack `X`,
- absolute predicted input stack `U`.

Then:

```matlab
Jqp = Upsilon*gamma + Epsilon;
W   = -Delta - Upsilon*phi;
```

and:

```matlab
Jqp*U <= cvec + W*x.
```

Therefore, no structural change to `Jqp` or `W` is required when switching from
the current hybrid implementation to the literal absolute-variable approach.

### 7.2 Terminal constraints

For `i = N`, the current code uses:

```matlab
E{N+1} = zeros(size(E0));
```

because there is no input $u_N$ in a horizon containing $N$ inputs.
The terminal block only constrains $x_N$, corresponding to the output rows
through `M0`.

The implementation currently allocates the full 4-row terminal block even though
its first two rows are zero and its last two rows constrain output. It is not
mathematically harmful, but the zero input rows are redundant.

### 7.3 Meaning of the solver RHS

The current code passes

```matlab
cvec + W*(x - x_inf)
```

to the QP.

This is the central inconsistency:

- `W` was derived from an absolute-state constraint substitution,
- the course formula requires `c + W*x`,
- but the code supplies deviation state `x - x_inf` to an absolute-bound vector
  `c`.

In the shifted approach, this call is valid only if `c` is also replaced by its
fully translated counterpart `c_delta`.

In the absolute approach, the state argument must be restored to `x` and the
optimization objective must be converted to absolute variables.

---

## 8. Recommended fix for this repository

The absolute-variable approach is the smallest consistent change for the current
implementation because:

1. `Jqp`, `W`, and `cvec` are already built in the same absolute form as the
   course.
2. The steady-state tracking requirement can be retained by changing the QP
   linear term.
3. Reference-dependent constraint translation is not required.

The conceptual implementation is:

```matlab
U_inf = repmat(u_inf(:), size(G, 1) / numel(u_inf), 1);
f_abs = F*(x - x_inf) - G*U_inf;

[Uopt, ~, exitflag] = quadprog( ...
    G, f_abs, ...
    Jqp, cvec + W*x, ...
    [], [], [], [], [], options);

u = Uopt(1);
```

For SISO models:

$$
\operatorname{size}(G,1)=N.
$$

For a MIMO plant with `m` inputs:

$$
\operatorname{size}(G,1)=Nm
$$

and the applied command is `Uopt(1:m)`.

The following existing expressions should remain unchanged in this approach:

```matlab
G = 2*(psi + gamma'*omega*gamma);
F = 2*gamma'*omega*phi;
Jqp = Upsilon*gamma + Epsilon;
cvec = absolute constraint vector;
W = -Delta - Upsilon*phi;
```

The following should not remain:

```matlab
u = Uopt(1) + u_inf;
```

unless the QP has been explicitly converted back to shifted variables.

---

## 9. Hessian symmetry warning

The matrix

$$
G=2(\Psi+\Gamma^T\Omega\Gamma)
$$

is symmetric in exact arithmetic if `P`, `Q`, and `R` are symmetric. Floating-point
matrix products can leave very small antisymmetric components, especially when a
physical state-space model contains entries with very different magnitudes.

`quadprog` warns and replaces the Hessian internally with

$$
\frac{G+G^T}{2}.
$$

The warning is repeated because `quadprog` is called at every simulation sample.

The standard numerical cleanup is to symmetrize once when constructing `G`:

```matlab
G = 2*(psi + gamma'*omega*gamma);
G = 0.5*(G + G');
```

This can also be checked by calculating:

```matlab
asymmetry = norm(G - G', 'fro') / max(norm(G, 'fro'), eps);
```

Symmetrizing `G` addresses the numerical warning. It does **not** address the
absolute-versus-shifted variable mismatch.

---

## 10. Solver-failure behavior

The existing constrained simulator replaces a failed QP result with:

```matlab
Uopt = zeros(size(G, 1), 1);
```

Under the current shifted implementation, this applies `u_inf`, which may itself
violate the configured bounds. Under the absolute implementation, it applies zero,
which may or may not be allowed and does not guarantee satisfaction of the
output constraints.

A failed QP should therefore not be treated as a normal successful control move.
For a final implementation, suitable behavior is one of:

- stop the simulation and report the infeasibility,
- hold the previous feasible command if one exists,
- enter a defined fallback controller with verified constraints,
- add soft-constraint/slack handling intentionally.

A zero result is only a feasible fallback if all affected constraints have been
checked and the previous/current state permits it. A solver failure is not proof
that zero is a valid command.

---

## 11. Feasibility conditions

Coordinate conversion is necessary but cannot repair an infeasible optimization
problem.

For the absolute formulation, the following must hold for exact steady-state
tracking:

$$
u_{\min}\le u_\infty\le u_{\max}.
$$

For the controlled output:

$$
y_{\min}\le r\le y_{\max}
$$

must at least hold at the target. A more complete prediction-horizon problem
also requires the plant to be able to transition from the current state without
violating any enforced state/output constraints.

The project assignment additionally specifies state limits for engine and wheel
speed and an input-rate limit. Those requirements are not represented by the
current four-row input/output block. Coordinate consistency and physical
feasibility are separate concerns:

- the coordinate fix makes constraints apply to the intended variable;
- feasibility determines whether a valid solution exists;
- additional physical limits require additional rows in `M`, `E`, and `b`.

The configured physical values also need to agree with the intended assignment.
For example, if the allowed engine torque is $0\le u\le120$, values of
`u_min = -150` and `u_max = 150` describe a different actuator model.

---

## 12. Recommended verification tests

### 12.1 Reference-at-origin test

Use a reference whose equilibrium is:

```matlab
x_inf = 0;
u_inf = 0;
```

In this case:

- absolute input and input correction are numerically identical;
- the constrained and unconstrained coordinate choices should agree when limits
  are inactive;
- this test can hide the original bug and therefore is not sufficient alone.

### 12.2 Nonzero-equilibrium test

Choose a reference with nonzero `u_inf`.

When the bounds are wide enough to be inactive:

```matlab
max(abs(u_constrained - u_unconstrained)) < tolerance
```

should hold throughout the run.

When a limit is active:

```matlab
all(u_constrained <= u_max + tolerance)
all(u_constrained >= u_min - tolerance)
```

must hold for the actually applied command, not merely for a plotted correction.

### 12.3 Constraint-slack check

At every sample, calculate:

```matlab
constraintSlack = (cvec + W*x) - Jqp*Uopt;
```

for the absolute formulation, or:

```matlab
constraintSlack = (cvec_delta + W*(x - x_inf)) - Jqp*DeltaUopt;
```

for the shifted formulation.

A successful feasible solution should have:

```matlab
min(constraintSlack) >= -tolerance
```

allowing only solver-level numerical tolerance.

The more important physical check is still:

```matlab
min(uHist) >= u_min - tolerance
max(uHist) <= u_max + tolerance
```

and the analogous output checks.

### 12.4 Explicit mapping test

After switching to absolute variables:

```matlab
U_unconstrained = U_inf - G$F*(x - x_inf));
```

With inactive constraints, `Uopt` should equal this vector to numerical
tolerance.

Equivalently:

```matlab
DeltaU_reference = -G$F*(x - x_inf));
U_reference = U_inf + DeltaU_reference;
u = Uopt(1);
u_reference = U_reference(1);
```

The two scalar values `u` and `u_reference` should agree when no constraint is
active.

### 12.5 Reference-switch test

Run through a coded reference transition. Verify:

- the active `x_inf` and `u_inf` change together at the intended sample;
- the shifted `cvec` changes at the same sample if Approach A is used;
- the absolute QP cost uses the new `U_inf` if Approach B is used;
- the applied input remains within bounds immediately before and immediately
  after the switch;
- no stale equilibrium from the previous reference is used.

### 12.6 Solver-status test

At every iteration:

```matlab
if exitflag <= 0 || isempty(Uopt)
    % Report/handle a failed optimization; do not silently claim a valid move.
end
```

A feasible QP should be required before a command is recorded as valid.

### 12.7 Model-validation test

After any correction to the project physical `A` matrix, validate:

- the continuous-time model against the provided validation input,
- the discrete-time model for `Ts = 0.01 s`,
- the expected steady-state relation $x_\infty=A_dx_\infty+B_du_\infty$,
- the expected output relation $C_dx_\infty=r$,
- the resulting `u_inf` feasibility.

This separates a physical-model problem from an MPC-coordinate problem.

---

## 13. Minimal diagnosis checklist

When constrained MPC behaves differently from unconstrained MPC:

1. Identify the actual `quadprog` decision variable:
   absolute `U` or deviation `DeltaU`.
2. Check whether the linear term `f` corresponds to that variable.
3. Check whether `Jqp`, `cvec`, and the state passed with `W` correspond to the
   same coordinate system.
4. Check whether the first applied input is `Uopt(1)` or
   `u_inf + DeltaUopt(1)`.
5. Check the physical command, not only the QP variable.
6. Check `exitflag`; a zero fallback is not automatically feasible.
7. Check whether `u_inf` itself is inside the physical limits.
8. Check whether all required project constraints have actually been encoded.
9. Check reference switches and any transition occurring inside the horizon.
10. Only after the coordinate model is consistent, investigate weights, horizon,
    solver tolerances, model matrices, and numerical conditioning.

---

## 14. Final conclusion

The course constraint derivation is correct for absolute variables:

$$
JU\le c+Wx.
$$

The original MPC tracking controller is correct for shifted variables:

$$
\Delta U^\star=-G^{-1}F\Delta x,
\qquad
u=u_\infty+\Delta u_0.
$$

The implementation bug comes from combining these two coordinate systems:

- shifted cost and shifted applied command,
- absolute constraint bounds.

Either implementation strategy is valid:

1. Translate every constraint bound to deviations and keep the applied command
   as `u_inf + DeltaUopt(1)`.
2. Keep the absolute documentation-style constraints, convert the QP cost to
   absolute `U`, and apply `Uopt(1)` directly.

For the current repository, the second option is the smallest change and is the
closest literal match to the laboratory documentation.
