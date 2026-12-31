# mudkipOS

64-bit operating system written in Zig

## Roadmap

- [ ] CPU
    - [X] Global Descriptor Table
    - [X] Interrupt Descriptor Table
    - [X] Task State Segment
    - [X] Programmable Interrupt Controller
    - [ ] Advanced Programmable Interrupt Controller
- [X] Memory
    - [X] Physical memory manager
    - [X] Virtual memory manager
    - [X] Heap allocator
- [ ] Drivers
    - [X] PS/2 Keyboard
    - [ ] PS/2 Mouse
    - [X] Programmable Interval Timer
    - [X] Real Time Clock
- [X] Multitasking
    - [X] Kernel threads
    - [X] Context switching
- [ ] Storage
    - [ ] Virtual filesystem
    - [ ] In-memory filesystem
    - [ ] AHCI
    - [ ] NVMe
    - [ ] VirtIO
    - [ ] FAT
    - [ ] ext2
- [ ] Networking
    - [ ] ARP
    - [ ] IPv4
    - [ ] IPv6
    - [ ] ICMP
    - [ ] ICMPv6
    - [ ] UDP
    - [ ] TCP
- [ ] Userspace
    - [ ] User mode
    - [ ] Executable loader
    - [ ] System calls
    - [ ] Inter-process communication
- [ ] Shell
    - [X] Bitmap font rendering
    - [X] Basic commands
    - [ ] Scripting parser

![mudkipOS screenshot](screenshot.png)