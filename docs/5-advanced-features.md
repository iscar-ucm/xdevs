# Advanced features

These advanced features are mostly implemented in xDEVS/Java. In the following, all the examples will be provided using the xDEVS/Java API.

## Wrappers

Adding compatibility between different DEVS simulation engines, and more specifically, between DEVS models developed in the same programming language, is the first step to designing a DEVS M&S interoperable framework. Thus, xDEVS incorporates adapters to interact with other simulation engines.

xDEVS includes wrappers for aDEVS 3.3 (in xDEVS/C++), DEVSJAVA 3 (in xDEVS/Java), and PyPDEVS 2.4.1 (in xDEVS/Python). The design of the other adapters follows the same pattern. Adding more wrappers is a straightforward process. The target model is added as an attribute, and each DEVS function elaborates a simple conversion. Using these adapters, xDEVS models can be easily combined with external DEVS libraries, especially in C++, Java, and Python.

Another important wrapper is `Coupled2Atomic`, which represents an abstraction of a coupled model with an atomic model. Due to the closure under coupling property of the DEVS formalism (borrowed from Systems theoretical closure under composition principle), we have an abstraction mechanism by which a coupled model can be executed like an atomic model. In traditional DEVS hierarchical modeling, a coupled model is merely a container and has corresponding coupled-simulators. Using the closure under coupling property, it can be transformed into an atomic model with the lowest level atomic simulator. This has been accomplished by implementing this adapter. The `Coupled2Atomic` wrapper takes special relevance in distributed simulations: when a model is split, and each part is simulated in different machines, a whole part can be a coupled model. Without this wrapper, partitioning a hierarchical model for distributed deployment is a challenge. This wrapper allows simulating the whole coupled model hierarchy as a single atomic model deployed on a specific machine.

![Figure: Hierarchical simulator assignment with Coupled2Atomic adapter.](./fig/coupled2atomic.png)

*Figure: Hierarchical simulator assignment with Coupled2Atomic adapter.*

Finally, the mechanism of building wrappers is also a powerful tool to provide interoperability between DEVS and non-DEVS models. We do not address this issue formally because there is no standard mechanism to communicate a DEVS wrapper with a non-DEVS model. The structure of the wrapper completely depends on the implementation of the non-DEVS model.

Below is the implementation of the `Coupled2Atomic` class in Java:

```java
/*
 * Copyright (C) 2024 José Luis Risco Martín <jlrisco@ucm.es>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 *
 * Contributors:
 *  - José Luis Risco Martín
 */

package xdevs.core.modeling;

import java.util.Collection;
import java.util.LinkedList;
import java.util.logging.Level;

import xdevs.core.examples.efp.Ef;
import xdevs.core.examples.efp.Processor;
import xdevs.core.simulation.Coordinator;
import xdevs.core.util.Constants;
import xdevs.core.util.DevsLogger;

/**
 * Class that makes a coupled model behave as an atomic model.
 * 
 * This class is used to simulate a coupled model as an atomic model.
 */
public class Coupled2Atomic extends Atomic {

    /**
     * The coupled model to simulate as an atomic model.
     */
    protected Coupled coupled;

    /**
     * Constructor of the class.
     * @param model The coupled model to simulate as an atomic model.
     */
    public Coupled2Atomic(Coupled model) {
        super(model.getName());
        this.coupled = model;
        for (Port<?> port : coupled.getInPorts()) {
            super.addInPort(port);
        }
        for (Port<?> port : coupled.getOutPorts()) {
            super.addOutPort(port);
        }
    }

    @Override
    public void initialize() {
        initialize(coupled);
        super.setPhase("PHASE_" + super.getName());
    }

    @Override
    public void exit() {
        exit(coupled);
    }

    @Override
    public void deltint() {
        deltfcn(super.getSigma(), coupled);
    }

    @Override
    public void deltext(double e) {        
        deltfcn(e, coupled);
        // Important: super.resume(e) must go here, at the end.
        super.resume(e);
    }

    @Override
    public void deltcon(double e) {
        deltfcn(e, coupled);
    }

    @Override
    public void lambda() {
        lambda(coupled);
    }

    @Override
    public double ta() {
        super.setSigma(ta(coupled));
        return super.getSigma();
    }

    /**
     * Initializes the components of the coupled model.
     * @param model The coupled model to initialize.
     */
    private void initialize(Coupled model) {
        for (Component component : model.getComponents()) {
            if (component instanceof Atomic) {
                component.initialize();
            } else if (component instanceof Coupled) {
                initialize((Coupled)component);
            }
        }
    }

    /**
     * Called when the simulation ends.
     * @param model The coupled model to exit.
     */
    private void exit(Coupled model) {
        for (Component component : model.getComponents()) {
            if (component instanceof Atomic) {
                component.exit();
            } else if (component instanceof Coupled) {
                exit((Coupled)component);
            }
        }
    }

    /**
     * xDEVS-like transition function. This method decides the next transition function to execute.
     * @param e The elapsed time.
     * @param model The coupled model to execute the transition function.
     */
    private void deltfcn(double e, Coupled model) {
        if(!model.isInputEmpty())
            propagateInput(model);
        for (Component component : model.getComponents()) {
            if (component instanceof Atomic) {
                Atomic atomic = (Atomic)component;
                if (!atomic.isInputEmpty()) {
                    if (e == atomic.getSigma()) {
                        atomic.deltcon(e);
                    } 
                    else {                        
                        atomic.deltext(e);
                    }
                }
                else if (e == atomic.getSigma()) {
                    atomic.deltint();
                }
            } else if (component instanceof Coupled) {
                deltfcn(e, (Coupled)component);
            }
        }
        clear(model);
    }

    /**
     * Executes the output function of the components of the coupled model.
     * @param model The coupled model to execute the output function.
     */
    private void lambda(Coupled model) {
        for (Component component : model.getComponents()) {
            if (component instanceof Atomic) {
                Atomic atomic = (Atomic)component;
                if(atomic.getSigma()==super.getSigma())
                    atomic.lambda();
            } else if (component instanceof Coupled) {
                lambda((Coupled)component);                
            }
        }
        propagateOutput(model);
    }

    /**
     * Propagates the input values to the components of the coupled model.
     * @param model The coupled model to propagate the input values.
     */
    private void propagateInput(Coupled model) {
        LinkedList<Coupling<?>> eic = model.getEIC();
        eic.forEach((c) -> {
                c.propagateValues();
            });
    }

    /**
     * Propagates the output values to the components of the coupled model.
     * @param model The coupled model to propagate the output values.
     */
    private void propagateOutput(Coupled model) {
        LinkedList<Coupling<?>> ic = model.getIC();
        ic.forEach((c) -> {
                c.propagateValues();
            });

        LinkedList<Coupling<?>> eoc = model.getEOC();
        eoc.forEach((c) -> {
                c.propagateValues();
            });
    }

    /**
     * Returns the time advance of the coupled model.
     * @param model The coupled model to get the time advance.
     * @return The time advance of the coupled model.
     */
    private double ta(Coupled model) {
        double sigma = Constants.INFINITY;
        for (Component component : model.getComponents()) {
            if (component instanceof Atomic) {
                Atomic atomic = (Atomic)component;
                if (atomic.ta() < sigma) {
                    sigma = atomic.ta();
                }
            } else if (component instanceof Coupled) {
                double sigma_aux = ta((Coupled)component);
                if (sigma_aux < sigma) {
                    sigma = sigma_aux;
                }
            }
        }
        return sigma;
    }

    /**
     * Clears the input and output ports of the components of the coupled model.
     * @param model The coupled model to clear the input and output ports.
     */
    private void clear(Coupled model) {
        for (Component component : model.getComponents()) {
            if (component instanceof Atomic) {
                Collection<Port<?>> inPorts;
                inPorts = component.getInPorts();
                inPorts.forEach((port) -> {
                        port.clear();
                    });
                Collection<Port<?>> outPorts;
                outPorts = component.getOutPorts();
                outPorts.forEach((port) -> {
                        port.clear();
                    });    
            }
            else if (component instanceof Coupled) {
                clear((Coupled)component);
            }
        }
        Collection<Port<?>> inPorts;
        inPorts = model.getInPorts();
        inPorts.forEach((port) -> {
                port.clear();
            });
        Collection<Port<?>> outPorts;
        outPorts = model.getOutPorts();
        outPorts.forEach((port) -> {
                port.clear();
            });
    }

    public static void main(String[] args) {
        DevsLogger.setup(Level.FINE);
        Coupled coupled = new Coupled("Coupled2Atomic-EFP");
        Processor processor = new Processor("processor", 3);
        coupled.addComponent(processor);
        Atomic ef = new Coupled2Atomic(new Ef("ef", 1, 100));
        coupled.addComponent(ef);
        coupled.addCoupling(ef.getOutPort("out"), processor.getInPort("in"));
        coupled.addCoupling(processor.getOutPort("out"), ef.getInPort("in"));


        Coordinator coordinator = new Coordinator(coupled);
        coordinator.initialize();
        coordinator.simulate(Long.MAX_VALUE);
        coordinator.exit();
    }
}
```

This class allows a coupled model to be simulated as an atomic model, facilitating the integration and interoperability of DEVS models across different simulation engines and programming languages.

## Models Flattening

Model flattening is often used to simplify models for simulation efficiency and reduce the overheads introduced by message passing between coordinators in complex models with deep hierarchies. This technique takes advantage of the closure under coupling property to generate an equivalent single-level model from the original model. Hence, the intermediate coupled models are eliminated, and the message passing happens directly between all the atomic models. This algorithm has been incorporated in all the xDEVS branches, allowing this transformation when specifying the simulation root coordinator.

The following Java code demonstrates how to perform a flattened simulation of the EFP model using the xDEVS framework:

```java
public class Efp extends Coupled {

    /**
     * Constructor
     * @param name Model name
     * @param generatorPeriod Generator period
     * @param processorPeriod Processor period
     * @param transducerPeriod Transducer period
     */
    public Efp(String name, double generatorPeriod, double processorPeriod, double transducerPeriod) {
        super(name);

        Ef ef = new Ef("ef", generatorPeriod, transducerPeriod);
        super.addComponent(ef);
        Processor processor = new Processor("processor", processorPeriod);
        super.addComponent(processor);

        super.addCoupling(ef.oOut, processor.iIn);
        super.addCoupling(processor.oOut, ef.iIn);
    }

    public static void main(String args[]) {
        DevsLogger.setup(Level.FINE);
        Efp efp = new Efp("efp", 1, 3, 100);
        Coordinator coordinator = new Coordinator(efp, true); // Flattened simulation
        coordinator.initialize();
        coordinator.simulate(Long.MAX_VALUE);
        coordinator.exit();
    }
}
```

The `Coordinator` includes a constructor that accepts a boolean parameter `flatten`. If `flatten` is set to `true`, the model is flattened before the simulation begins. The `Efp` class defines a coupled model with components `Ef` and `Processor`, and their respective couplings.

To perform a flattened simulation of the EFP model, create the coordinator as follows:

```java
Coordinator coordinator = new Coordinator(efp, true);
```

This will ensure that the model is flattened, eliminating intermediate coupled models and allowing direct message passing between all atomic models, thus improving simulation efficiency.

## Parallel simulation

Parallel simulation in xDEVS allows you to run simulations using multiple threads, which can significantly speed up the process, especially for complex models. This is particularly useful when your model has many components that can be computed independently.

### Java

Here's how you can use the parallel simulation feature:

1.  **Setup the Model**: First, define your model as usual. Let's say you have a model named `Gpt` that you want to simulate.

2.  **Choose the Coordinator**: For parallel simulation, use the `CoordinatorParallel` class. This coordinator can automatically distribute the simulation tasks across multiple threads.

3.  **Initialization**: Initialize the coordinator with your model. You can specify the number of threads, or let the system decide based on the available processors.

4.  **Run the Simulation**: Start the simulation. The coordinator manages how tasks are distributed and executed in parallel, ensuring that all parts of the model are synchronized correctly.

5.  **Completion**: Once the simulation is complete, you can shut down the coordinator and handle the results.

Here is a simple example of how to set up and run a parallel simulation:

```java
// Import necessary xDEVS classes
import xdevs.core.modeling.Coupled;
import xdevs.core.simulation.parallel.CoordinatorParallel;

public class SimulationExample {
    public static void main(String[] args) {
        // Create your model
        Coupled model = new Gpt("gpt", 1, 100);

        // Create a parallel coordinator with the model
        CoordinatorParallel coordinator = new CoordinatorParallel(model);

        // Initialize the simulation
        coordinator.initialize();

        // Run the simulation for a maximum number of iterations
        coordinator.simulate(Long.MAX_VALUE);

        // Exit the simulation
        coordinator.exit();
    }
}
```

In this setup, the `CoordinatorParallel` handles the distribution of tasks across threads, making the simulation run faster than a sequential approach, especially for large models. This method is effective for reducing simulation time and is ideal for performance-critical simulations.

### C++

xDEVS/C++ provides an equivalent shared-memory parallel coordinator, `CoordinatorParallel` (`src/xdevs/core/simulation/parallel`). It is a drop-in replacement for the root `Coordinator`:

```cpp
#include <limits>
#include "xdevs/core/simulation/parallel/CoordinatorParallel.h"

int main() {
    MyCoupledModel model("model");

    // 8 threads. With 0 (or no argument), one thread per available core
    CoordinatorParallel coordinator(&model, 8);

    coordinator.initialize();
    coordinator.simulate(std::numeric_limits<double>::infinity());
    coordinator.exit();
    return 0;
}
```

Since it is based on `std::thread` (C++11), compile and link with `-pthread`.

#### How it works

The hierarchy of coordinators is built as usual, but all the atomic simulators of the whole model are collected into a flat list. In this way, the work is distributed among all the atomic models, regardless of the depth of the hierarchy. In every simulation cycle:

1.  **Output** (`lambda`): the output functions of the atomic models are executed in parallel. Then, the output values are propagated through the couplings (IC and EOC) sequentially, from the innermost coupled models to the root.
2.  **Transition** (`deltfcn`): the input values are propagated through the EICs sequentially, from the root to the innermost coupled models. Then, the transition functions ($\delta_{int}$, $\delta_{ext}$ or $\delta_{con}$) of the atomic models are executed in parallel. The ports of each atomic model are cleared right after its transition, since its outputs were already propagated and its inputs already consumed. This saves one synchronization barrier per cycle.
3.  **Clear**: the ports of the coupled models are cleared.

A pool of persistent threads is created with the coordinator, and destroyed with it. The calling thread also takes part in every parallel phase. Atomic models are processed in chunks that threads grab dynamically, so the load is balanced even when only a few atomic models are imminent. If a model throws an exception in a worker thread, the exception is rethrown in the calling thread.

#### Requirements for the models

The functions of two different atomic models may be executed at the same time, although the functions of a single atomic model are never executed concurrently. Therefore, atomic models must not share mutable state without synchronization. For example, the static event counters of the DEVStone atomic model are declared as `std::atomic<long>`. Events (`std::shared_ptr`) can be safely shared among models, as long as they are not modified after being sent.

#### Performance

Threads synchronize twice per simulation cycle. Thus, parallel simulation only pays off when atomic models perform a significant amount of computation in their functions: with very light models, the sequential `Coordinator` is faster. The DEVStone benchmark included in xDEVS/C++ (`src/xdevs/examples/DevStone`) can be used to evaluate both coordinators:

```shell
./devstone <-w width> <-d depth> <-b {LI | HI | HO | HOmod}> [-m max_events=1]
           [-t threads=1] [-i int_delay=0] [-e ext_delay=0]
```

where `-t` selects the coordinator (`1`: sequential `Coordinator`, `N>1`: `CoordinatorParallel` with `N` threads, `0`: one thread per core), and `-i`/`-e` set the CPU time (in seconds) that every atomic model spends in its internal/external transition functions. For instance, on a 16-core machine:

```shell
./devstone -b HO -w 50 -d 10 -i 0.0001 -e 0.0001 -t 1   # Simulation time (s): 2.21551
./devstone -b HO -w 50 -d 10 -i 0.0001 -e 0.0001 -t 0   # Simulation time (s): 0.181504 (16 threads)
```

The `scripts/DevStoneBenchmark.sh` script of xDEVS/C++ runs a whole DEVStone campaign for a list of thread counts (e.g., `1,2,4,8,16`).

## Distributed Simulation

Distributed simulation in xDEVS allows you to run simulations across multiple machines or processes, which can significantly enhance performance and scalability for complex models. Distributed simulation involves splitting the simulation tasks across different machines or processes. Each machine or process runs a part of the model, and they communicate with each other to synchronize the simulation. This setup can be complex, requiring the deployment of virtual machines, containers, or other distributed infrastructures. However, for testing purposes, you can run a distributed simulation on a single computer by using multiple terminals.

### Setting Up a Distributed Simulation

1.  **Prepare the Model**: Define your coupled model and its components. Each component will run on a different process or machine.

2.  **Create Configuration Files**: Use XML files to specify the configuration of the coupled model and its components, including their network addresses and ports.

3.  **Run the Coordinator**: The coordinator manages the overall simulation and synchronizes the components. It reads the configuration file and initializes the simulation.

4.  **Run the Simulators**: Each simulator runs a part of the model. They read the configuration file to know their role and communicate with the coordinator.

### Example

Below is an example of how to set up and run a distributed simulation using xDEVS.

#### XML Configuration File

Create an XML file to define the coupled model and its components:

```xml
<?xml version="1.0" encoding="UTF-8" ?>
<coupled name="GPT" class="xdevs.core.examples.efp.Efp" host="127.0.0.1" mainPort="5000" auxPort="6000">
  <atomic name="processor" class="xdevs.core.examples.efp.Processor" host="127.0.0.1" mainPort="5001" auxPort="6001">
    <constructor-arg value="3.0"/>
  </atomic>
  <atomic name="generator" class="xdevs.core.examples.efp.Generator" host="127.0.0.1" mainPort="5002" auxPort="6002">
    <constructor-arg value="1.0"/>
  </atomic>
  <atomic name="transducer" class="xdevs.core.examples.efp.Transducer" host="127.0.0.1" mainPort="5003" auxPort="6003">
    <constructor-arg value="100.0"/>
  </atomic>
  <connection componentFrom="processor" portFrom="oOut" componentTo="transducer" portTo="iSolved"/>
  <connection componentFrom="generator" portFrom="oOut" componentTo="processor" portTo="iIn"/>
  <connection componentFrom="generator" portFrom="oOut" componentTo="transducer" portTo="iArrived"/>
  <connection componentFrom="transducer" portFrom="oOut" componentTo="generator" portTo="iStop"/>
</coupled>
```

#### Java Class to Run Distributed Simulation

Create a Java class to run the distributed simulation:

```java
import java.io.File;
import java.io.IOException;
import java.util.logging.Level;
import java.util.logging.Logger;
import javax.xml.parsers.DocumentBuilderFactory;
import javax.xml.parsers.ParserConfigurationException;
import org.w3c.dom.Document;
import org.w3c.dom.Element;
import org.xml.sax.SAXException;
import xdevs.core.simulation.CoordinatorDistributed;
import xdevs.core.simulation.SimulatorDistributed;
import xdevs.core.util.DevsLogger;

public class RunDistributedSimulation {

    private static final Logger LOGGER = Logger.getLogger(RunDistributedSimulation.class.getName());

    public static void main(String[] args) {
        if(args.length > 0) {
            String fileName = args[0];
            Element xmlCoupled;
            try {
                Document xmlCoupledModel = DocumentBuilderFactory.newInstance().newDocumentBuilder().parse(new File(fileName));
                xmlCoupled = (Element) xmlCoupledModel.getElementsByTagName("coupled").item(0);
            } catch (IOException | ParserConfigurationException | SAXException ex) {
                Logger.getLogger(CoupledDistributed.class.getName()).log(Level.SEVERE, null, ex);
                return;
            }
            DevsLogger.setup(Level.INFO);
            if(args.length == 2) { // Simulator
                String atomicName = args[1];                                        
                CoupledDistributed gpt = new CoupledDistributed(xmlCoupled);
                LOGGER.info("Run " + atomicName + " .....");
                new SimulatorDistributed(gpt, atomicName);
            } else if(args.length == 1) { // Coordinator
                LOGGER.info("Run Coordinator .....");
                CoupledDistributed gpt = new CoupledDistributed(xmlCoupled);
                CoordinatorDistributed coordinator = new CoordinatorDistributed(gpt);
                long start = System.currentTimeMillis();
                coordinator.initialize();
                coordinator.simulate(Long.MAX_VALUE);
                coordinator.exit();
                long end = System.currentTimeMillis();
                double time = (end - start) / 1000.0;
                LOGGER.info("TIME: " + time);
            }
        } else {
            LOGGER.info("Check the arguments: Two for Simulator(file name and atomic name) and One for Coordinator(file name)");
        }
    }
}
```

### Running the Simulation

1.  **Start the Coordinator**: Open a terminal and run the coordinator with the XML configuration file as an argument:

    ```bash
    java RunDistributedSimulation config.xml
    ```

2.  **Start the Simulators**: Open separate terminals for each simulator and run them with the XML configuration file and the name of the atomic model they simulate:

    ```bash
    java RunDistributedSimulation config.xml processor
    java RunDistributedSimulation config.xml generator
    java RunDistributedSimulation config.xml transducer
    ```

Distributed simulation in xDEVS allows for efficient and scalable simulation of complex models by distributing the workload across multiple machines or processes. By following the steps outlined above, you can set up and run distributed simulations, leveraging the power of xDEVS to handle large-scale simulations effectively.

## Real-time simulation

Real-time simulation in xDEVS allows you to run simulations that synchronize with real-world time, making it possible to interact with the simulation in real-time or to integrate it with real-time systems. This feature is particularly useful for applications such as hardware-in-the-loop testing, real-time control systems, and interactive simulations.

The real-time simulation in xDEVS is managed by the `RTCentralCoordinator` class, which extends the capabilities of the `CoordinatorParallel` to support real-time execution. The `RTCentralCoordinator` ensures that the simulation clock progresses in sync with the real-world clock, scaled by a user-defined factor.

### Key Features

1.  **Time Scaling**: The `RTCentralCoordinator` allows you to scale the simulation time relative to real-world time. This means you can run the simulation faster or slower than the actual system. The time scaling factor is set using the `setTimeScale` method.

2.  **Real-time Synchronization**: The coordinator ensures that the simulation events are processed in real-time, maintaining synchronization with the real-world clock.

3.  **Parallel Execution**: Leveraging the `CoordinatorParallel`, the real-time coordinator can distribute simulation tasks across multiple threads, enhancing performance.

### Setting Up a Real-time Simulation

To set up a real-time simulation using xDEVS, follow these steps:

1.  **Define the Model**: Create your coupled model as usual. For example, let's use the `Efp` model.

2.  **Initialize the Real-time Coordinator**: Instantiate the `RTCentralCoordinator` with your model.

3.  **Set the Time Scale**: Define the time scaling factor to control the speed of the simulation relative to real-world time.

4.  **Run the Simulation**: Start the simulation for a specified duration.

### Example

Below is an example demonstrating how to set up and run a real-time simulation using the `RTCentralCoordinator`:

```java
import java.util.logging.Level;
import xdevs.core.examples.efp.Efp;
import xdevs.core.simulation.realtime.RTCentralCoordinator;
import xdevs.core.util.DevsLogger;

public class RealTimeSimulationExample {
    public static void main(String[] args) {
        double timeStart = System.currentTimeMillis();
        DevsLogger.setup(Level.FINE);

        // Create the EFP model
        Efp efp = new Efp("EFP", 1, 3, 20);

        // Initialize the real-time coordinator with the model
        RTCentralCoordinator coordinator = new RTCentralCoordinator(efp);
        coordinator.initialize();

        // Set the time scale factor (e.g., 0.1 for 10x faster than real-time)
        coordinator.setTimeScale(0.1);

        // Run the simulation for 60 seconds of real-time
        coordinator.simulate(60.0);

        double timeEnd = System.currentTimeMillis();
        System.out.println("Total execution time: " + (timeEnd - timeStart) + "ms");
    }
}
```

### Explanation

1.  **Model Initialization**: The `Efp` model is created and passed to the `RTCentralCoordinator`.

2.  **Time Scale Setting**: The `setTimeScale` method is used to set the time scaling factor. In this example, a factor of `0.1` means the simulation runs 10 times faster than real-time.

3.  **Simulation Execution**: The `simulate` method starts the real-time simulation for 60 seconds of real-world time.

### Conclusion

Real-time simulation in xDEVS provides a powerful tool for applications requiring synchronization with real-world time. By using the `RTCentralCoordinator`, you can control the speed of your simulation, interact with it in real-time, and leverage parallel execution for enhanced performance. This feature is essential for developing and testing real-time systems and interactive applications.

## Hardware in the loop

## Hardware-in-the-Loop (HIL) Simulation with xDEVS

Hardware-in-the-Loop (HIL) simulation is a powerful technique that integrates real hardware components into a simulation environment. This allows for testing and validation of systems in a more realistic setting, where the hardware interacts with the simulated environment in real-time. The xDEVS framework supports HIL simulation by providing real-time simulation capabilities and flexible communication interfaces.

To follow the following sections, we refer the reader to:

- Óscar Fernández-Sebastián, Román Cárdenas, Patricia Arroba and José L. Risco-Martín (2024). A novel real-time DEVS simulation architecture with hardware-in-the-loop capabilities. Proceedings of the 2024 Annual Modeling and Simulation Conference (ANNSIM'24).

### Setting Up HIL Simulation in xDEVS

To set up a HIL simulation using xDEVS, follow these steps:

1.  **Define the DEVS Model**: Create your DEVS model as usual. This model will represent the part of the system that is simulated.

2.  **Implement Input and Output Handlers**: Use the provided input and output handlers to interface with the hardware. These handlers will manage the communication between the DEVS model and the hardware components.

3.  **Configure the Real-Time Manager**: Set up the real-time manager to handle the timing and synchronization of the simulation with the real world.

4.  **Run the Simulation**: Initialize and run the simulation, ensuring that the real-time manager and handlers are correctly configured to interact with the hardware.

### Example: HIL Simulation with MQTT Protocol

Below is an example of how to set up a HIL simulation using the MQTT protocol for communication between the DEVS model and the hardware.

#### Step 1: Define the DEVS Model

Create a DEVS model that represents the system to be simulated. For this example, let's assume we have a simple model of a store cashier system.

```java
public class StoreCashier extends Coupled {
    public StoreCashier(String name) {
        super(name);
        // Add components and couplings
    }
}
```

#### Step 2: Implement Input and Output Handlers

Use the provided MQTT input and output handlers to manage communication with the hardware.

```python
from xdevs.abc.handler import InputHandler, OutputHandler
from xdevs.sim import RealTimeManager, RealTimeCoordinator

class MQTTInputHandler(InputHandler):
    def __init__(self, subscriptions, **kwargs):
        super().__init__(**kwargs)
        self.subscriptions = subscriptions
        self.client = MQTTClient(event_queue=self.queue)

    def initialize(self):
        self.client.connect('mqtt_broker_address', 1883, 60)
        for topic, qos in self.subscriptions.items():
            self.client.subscribe(topic, qos)
        self.client.loop_start()

    def run(self):
        while True:
            event = self.queue.get()
            self.push_event(event)

class MQTTOutputHandler(OutputHandler):
    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.client = MQTTClient()

    def initialize(self):
        self.client.connect('mqtt_broker_address', 1883, 60)
        self.client.loop_start()

    def run(self):
        while True:
            topic, payload = self.pop_event()
            self.client.publish(topic, payload)
```

#### Step 3: Configure the Real-Time Manager

Set up the real-time manager to handle the timing and synchronization of the simulation.

```python
manager = RealTimeManager(max_jitter=0.2, time_scale=1, event_window=0.5)
manager.add_input_handler('mqtt', subscriptions={'topic/input': 0})
manager.add_output_handler('mqtt', topic='topic/output')
```

#### Step 4: Run the Simulation

Initialize and run the simulation using the real-time coordinator.

```python
model = StoreCashier("StoreCashier")
coordinator = RealTimeCoordinator(model, manager)
coordinator.simulate_rt(60.0)  # Run the simulation for 60 seconds of real-time
```

### Conclusion

By following these steps, you can set up a HIL simulation using xDEVS. The real-time manager and input/output handlers provide a flexible and powerful way to integrate hardware components into your simulation, allowing for more realistic and comprehensive testing of your system. This approach is particularly useful for applications such as hardware-in-the-loop testing, real-time control systems, and interactive simulations.
