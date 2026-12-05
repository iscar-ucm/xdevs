# xDEVS

## Introduction

xDEVS stands for *A cross-platform (x) Discrete EVent System simulator*. This library includes a set of C, C++, C#, Go, Java, Python and Rust repositories that provide an event-driven simulation interface. This interface follows the formalism *Discrete Event System Specification (DEVS)*. The project final goal is to elaborate the fastest DEVS simulation interface with capacity to simulate models in virtual and real time, and to run simulations in sequential (single-threaded), parallel (multi-threaded) and distributed (not shared memory) architectures.

Research in the xDEVS interface can be found in [xDEVS: A toolkit for interoperable modeling and simulation of formal discrete event systems](https://doi.org/10.1002/spe.3168). Please, cite our article in case you find xDEVS useful. This way we can gain visibility:

- Risco-Martín, JL, Mittal, S, Henares, K, Cardenas, R, Arroba, P. xDEVS: A toolkit for interoperable modeling and simulation of formal discrete event systems. Softw Pract Exper. 2022; 1- 42. [doi:10.1002/spe.3168](https://doi.org/10.1002/spe.3168)

There are seven repositories associated with xDEVS, each one offering the equivalent simulation interface for each corresponding programming language.

- xDEVS/C ([xdevs.c](https://github.com/iscar-ucm/xdevs.c))
- xDEVS/C++ ([xdevs.cpp](https://github.com/iscar-ucm/xdevs.cpp))
- xDEVS/C# ([xdevs.cs](https://github.com/iscar-ucm/xdevs.cs))
- xDEVS/Go ([xdevs.go](https://github.com/iscar-ucm/xdevs.go))
- xDEVS/Java ([xdevs.java](https://github.com/iscar-ucm/xdevs.java)) - [API documentation](https://iscar-ucm.github.io/xdevs.java)
- xDEVS/Python ([xdevs.py](https://github.com/iscar-ucm/xdevs.py))
- xDEVS/Rust ([xdevs.rs](https://github.com/iscar-ucm/xdevs.rs))
- xDEVS/Rust for embedded systems ([xdevs_no_std.rs](https://github.com/iscar-ucm/xdevs_no_std.rs))

All the repositories are included as submodules inside this main repository.

The xDEVS user's manual can be found [here](https://iscar-ucm.github.io/xdevs/).

## Top features

- PDEVS Modeling and Simulation formalism
- Object-Oriented Programming
- Support for sequential, parallel and distributed (this last feature only in Java and Python, for now) architectures.
- Good performance, compared to other simulation engines

## Quick start

Switch to the corresponding particular language. A README file will be found to start with minimal examples and demos.
