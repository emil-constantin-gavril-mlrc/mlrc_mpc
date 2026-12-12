# State-Space Model Predictive Control Project

University coursework project for studying and implementing **Model Predictive Control (MPC)** for linear dynamic systems, with MATLAB/Simulink models and JSON-based experiment configuration.

The repository currently focuses on state-space MPC. It includes:

- a two-state DC-motor laboratory model;
- a three-state drivetrain project model;
- unconstrained MPC;
- constrained MPC using `quadprog`;
- zero and time-varying reference schedules;
- steady-state target calculation;
- closed-loop plotting and result collection;
- bounded tuning of diagonal \(P\), \(Q\), and \(R\) matrices.

Input-output/Diophantine-equation MPC is also available for both models through an unchanged
polynomial RST implementation.

## Current implementation

### State-space models

Experiment definitions are stored as JSON:

- `src/laboratory/laboratory_ss.json` — two-state DC-motor laboratory model.
- `src/project/project_ss.json` — three-state drivetrain project model.
- `src/laboratory/laboratory_io.json` — DC-motor transfer-function and I/O-MPC settings.
- `src/project/project_io.json` — drivetrain transfer function derived from the current
  `project_ss.json` state-space model, with the same physical data and constraints.

Each configuration contains:

- physical parameters;
- continuous-time state-space expressions \(A,B,C,D\);
- MPC penalty matrices \(P,Q,R\);
- input/output constraints;
- zero and coded reference schedules.

MATLAB expressions in the JSON matrices are resolved against the physical parameter values, after which the models are discretized using the selected sampling time.

### MPC implementation

The main reusable entry point is:

```matlab
result = runMPCStudy(Ts, sim_T, x0, jsonFile, runMode, referenceMode, N);
```

Supported modes:

- `runMode`: `"unconstrained"` or `"constrained"`
- `referenceMode`: `"zero"` or `"coded"`

The implementation:

1. loads and resolves the state-space model from JSON;
2. discretizes the model;
3. builds the scheduled reference history;
4. computes the corresponding steady-state targets \(x_\infty,u_\infty\);
5. constructs MPC prediction and cost matrices \(\Phi,\Gamma,G,F\);
6. either:
   - applies the unconstrained gain directly, or
   - solves a constrained quadratic program with `quadprog`;
7. simulates the closed loop and plots states, outputs, and inputs.

Main simulation helpers are in `src/helpers/`:

| File | Purpose |
|---|---|
| `resolveJsonSSModel.m` | Resolve JSON matrices and reference schedules |
| `runMPCStudy.m` | Build and run one MPC scenario |
| `solveReferenceSchedule.m` | Compute equilibrium state/input targets |
| `simulateAndPlotMPC.m` | Simulate unconstrained MPC |
| `simulateAndPlotMPC_QP.m` | Simulate constrained MPC using `quadprog` |
| `tunePQRWeightsFromJson.m` | Tune diagonal penalty matrices and optionally save them |
| `runOpenLoop.m` | Open-loop plant helper |
| `runMPCStudyIO.m` | Build and run an input-output MPC scenario |
| `solveDiophantineIO.m` | Solve the recursive Diophantine equations and prediction matrix |
| `computeRST_IO.m` | Compute the predictive RST control polynomials |
| `simulateAndPlotMPC_IO.m` | Simulate and plot an RST closed loop |

Run the input-output implementation with:

```matlab
result = runMPCStudyIO( ...
    0.02, 2, "./laboratory/laboratory_io.json", "coded", 3);
```

`src/main.m` contains prepared experiments for the laboratory and project models.

### Penalty-matrix tuning

`tunePQRWeightsFromJson` performs bounded log-space optimization of positive diagonal entries in \(P,Q,R\). It:

- preserves intentionally zero diagonal entries;
- follows the active scheduled reference during simulation;
- uses finite/validated search values;
- fixes one positive \(R\) entry to remove common-scale ambiguity;
- reports the optimization cost and status;
- returns tuned `P`, `Q`, `R`, and the logarithmic parameters.

Optional JSON persistence is enabled with `saveResults=true`:

```matlab
[P, Q, R, wBest] = tunePQRWeightsFromJson( ...
    cfg_file, Ts, sim_T, x0, "coded", horizon, true);
```

The save operation surgically replaces only the `penalMatrices` object. Other JSON content, including reference schedules, is preserved. A `.tuning.bak` backup is created before replacement.

## Documentation and known issues

Course material and project documentation are stored in `doc/`.

Detailed implementation findings are maintained in:

- [`doc/ISSUES.md`](doc/ISSUES.md)

That document currently covers:

- the coordinate mismatch between absolute and shifted constrained-MPC variables;
- absolute-variable and deviation-variable formulations;
- construction of `Jqp`, `cvec`, and `W`;
- the relation between the QP decision variable and the applied plant input;
- scheduled-reference behavior;
- constrained/unconstrained command consistency;
- Hessian symmetry warnings;
- feasibility, solver-failure behavior, and verification checks.

The project drivetrain state matrix and its derivation from the supplied physical equations are also discussed during development. Known issues should be addressed and recorded in `doc/ISSUES.md` before being considered resolved.

## Current status

Implemented:

- [x] JSON-based laboratory and project state-space models
- [x] continuous-to-discrete conversion
- [x] MPC prediction and cost-matrix construction
- [x] unconstrained state-space MPC
- [x] constrained state-space MPC through `quadprog`
- [x] scheduled references and steady-state targets
- [x] closed-loop simulation and plotting
- [x] robust diagonal \(P,Q,R\) tuning
- [x] optional surgical JSON updates for tuned penalties
- [x] input-output/Diophantine MPC and RST control for laboratory and project configurations

In progress / not yet integrated:

- [ ] resolve the absolute-versus-shifted constrained-MPC coordinate choice consistently in source code;
- [ ] extend verification of all project model constraints;
- [ ] consolidate temporary experiment scripts and reports.

## Running the MATLAB project

Open MATLAB in the `src` directory so that the relative configuration paths used by `main.m` are valid:

```matlab
cd src
main
```

Individual experiments can be run with `runMPCStudy`, for example:

```matlab
addpath(genpath(fullfile(pwd, "helpers")))

result = runMPCStudy( ...
    0.01, ...
    30, ...
    [0; 10; 0], ...
    "./project/project_ss.json", ...
    "constrained", ...
    "coded", ...
    3);
```

MATLAB requirements include the Control System Toolbox and Optimization Toolbox.

## Repository layout

```text
.
|-- src/
|   |-- main.m
|   |-- helpers/
|   |-- laboratory/
|   `-- project/
|-- doc/
|   |-- ISSUES.md
|   |-- Laboratory_SS.pdf
|   |-- Project_theme.pdf
|   `-- other course materials
|-- _scratch/
`-- _scratch2/
```

`_scratch` and `_scratch2` contain exploratory scripts, extracted notes, and experiment/report artifacts. They should not be treated as the primary implementation.

## License

See [`LICENSE`](LICENSE).