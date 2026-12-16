# Overview 
The goal of this lab was to design and implement a SPI master module to set up the first part of the design project. SPI is a communication protocol, serial perpherial interace that sends and receives data from a MCU/SOC and peripheral devices, for this lab, it will be a PMOD that measures light level.

# Testing Strategy
4 submodules will be implemented that will make up the contents of the master SPI module, for clock division, shift register, chip select control, and finite state machine. Then the master module will connect all the 4 modules together and test benches for each submodule and the master will be written.

# Verification
Self checking test cases were written for each submodule and master, with display print outs visible so each required test can be quickly checked, as well as verifying the matching waveform.

# Issues
In order to run the correct simulation file, the current to be tested submodule needed to be set as the "top" file, which caused some confusion, but each module was able to pass each test.

# References
ECE520_SPI_Master Manual

