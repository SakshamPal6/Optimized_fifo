                                            // ============================================================
                                            //  File : fifo_opt_tb.sv
                                            //  TB for fifo_opt_design.sv
                                            //  Same structure as original TB — updated for new signals:
                                            //  almost_full, almost_empty, overflow, underflow, clr_err
                                            // ============================================================

                                            // ------------------------------------------------------------
                                            //  Transaction  — new fields added
                                            // ------------------------------------------------------------
class transaction;
    rand bit [1:0] oper;
    rand bit       rd, wr;
    rand bit [7:0] din;
    bit wr_en , rd_en;
    bit [7:0] dout;
    bit       full,  empty;
    // ── NEW ──
    bit       almost_full, almost_empty;
    bit       overflow,    underflow;
    bit [4:0] occupancy;
    bit clr_err;
    bit [4:0] cnt;
    constraint oper_func_valid {
      oper dist {1:/60 , 0:/20 , 2:/20 };
        oper != 3;
    }
    constraint wr_rd_from_oper {
        (oper == 2'b01) -> (wr == 1 && rd == 0);
        (oper == 2'b00) -> (wr == 0 && rd == 1);
        (oper == 2'b10) -> (wr == 1 && rd == 1);
    }
endclass


                                            // ------------------------------------------------------------
                                            //  Generator  — unchanged
                                            // ------------------------------------------------------------
class generator;
    transaction          t;
    mailbox #(transaction) mbx;
    mailbox #(transaction) mbxy;
    int count = 0;
    int i     = 0;
    event next;
    event nextgd;
    event done;
    function new(mailbox #(transaction) mbx, mailbox #(transaction) mbxy);
        this.mbx = mbx;
        this.mbxy = mbxy;
        t = new();
    endfunction
    task run();
        repeat(count) begin
            //transaction t = new();
            assert(t.randomize()) else $error("Randomization failed");
            i++;
            mbx.put(t);
            $display("[GEN] Oper : %0d  | Iteration : %0d", t.oper, i);
            @(nextgd);
            mbxy.put(t);
            @(next);
        end
        -> done;
    endtask
endclass


                                            // ------------------------------------------------------------
                                            //  Driver  — clr_err pulse added; rest unchanged
                                            // ------------------------------------------------------------
class driver;
    virtual fifo_if fif;
    event nextgd;
    mailbox #(transaction) mbx;
    transaction datac;
    function new(mailbox #(transaction) mbx );
        this.mbx = mbx;
    endfunction
    task reset();
        fif.rst     <= 1'b1;
        fif.rd      <= 1'b0;
        fif.wr      <= 1'b0;
        fif.din     <= 8'b0;
        fif.clr_err <= 1'b0;           // NEW — drive low during reset
        repeat(5) @(posedge fif.clk);
        fif.rst <= 1'b0;
        $display("[DRV] DUT Reset Done");
        $display("-----------------------------------------");
    endtask
    task write();
        integer i;
        @(posedge fif.clk);
        fif.rst <= 1'b0;
        fif.rd  <= 1'b0;
        fif.wr  <= 1'b1;
        fif.din <= $urandom_range(0, 255);
        -> nextgd;
        @(posedge fif.clk);
        $display("[DRV] -- Data Write  Din : %0d", fif.din);
        $display("[DRV] -- wr:%0d rd:%0d wr_en: %0d rd_en:%0d din:%0d dout:%0d full:%0d empty:%0d almost_full:%0d almost_empty:%0d overflow:%0d underflow:%0d cnt:%0d occupancy:%0d",
                    fif.wr, fif.rd,fif.wr_en,fif.rd_en,fif.din, fif.dout,
                    fif.full, fif.empty,
                    fif.almost_full, fif.almost_empty,
                    fif.overflow, fif.underflow,fif.cnt,
                    fif.occupancy);
        fif.wr  <= 1'b0;
        @(posedge fif.clk);
    endtask

    task read();
        integer i;
        @(posedge fif.clk);
        fif.rst <= 1'b0;
        fif.rd  <= 1'b1;
        fif.wr  <= 1'b0;
        -> nextgd;
        @(posedge fif.clk);
        $display("[DRV] -- Data Read");
        $display("[DRV] -- wr:%0d rd:%0d wr_en: %0d rd_en:%0d din:%0d dout:%0d full:%0d empty:%0d almost_full:%0d almost_empty:%0d overflow:%0d underflow:%0d cnt:%0d occupancy:%0d",
                    fif.wr, fif.rd,fif.wr_en,fif.rd_en, fif.din, fif.dout,
                    fif.full, fif.empty,
                    fif.almost_full, fif.almost_empty,
                    fif.overflow, fif.underflow,fif.cnt,
                    fif.occupancy);
        fif.rd  <= 1'b0;
        @(posedge fif.clk);
    endtask

    task readwrite();
        integer i;
        @(posedge fif.clk);
        fif.rst <= 1'b0;
        fif.rd  <= 1'b1;
        fif.wr  <= 1'b1;
        fif.din <= $urandom_range(0, 255);
        -> nextgd;
        @(posedge fif.clk);
        $display("[DRV] -- Data Write  Din : %0d", fif.din);
        $display("[DRV] -- Data Read");
        $display("[DRV] -- wr:%0d rd:%0d wr_en: %0d rd_en:%0d din:%0d dout:%0d full:%0d empty:%0d almost_full:%0d almost_empty:%0d overflow:%0d underflow:%0d cnt:%0d occupancy:%0d",
            fif.wr,fif.rd,fif.wr_en,fif.rd_en,fif.din,
            fif.dout,fif.full,fif.empty,fif.almost_full,
            fif.almost_empty,fif.overflow,fif.underflow,fif.cnt,fif.occupancy
            ); 
        fif.wr  <= 1'b0;
        fif.rd  <= 1'b0;
        @(posedge fif.clk);
    endtask

    task clear_errors();
        @(posedge fif.clk);
        fif.clr_err <= 1'b1;
        @(posedge fif.clk);
        fif.clr_err <= 1'b0;
        $display("[DRV] clr_err pulsed — overflow/underflow cleared");
    endtask

    task run();
        forever begin
            mbx.get(datac);
            if (datac.oper == 2'b1)
                write();
            else if(datac.oper == 2'b0)
                read();
            else if(datac.oper == 2'd2) begin
                readwrite();
            end
            else
                //writeread();
                $display("bhosdu");
        end
    endtask
endclass


                                            // ------------------------------------------------------------
                                            //  Monitor  — captures new signals alongside existing ones
                                            // ------------------------------------------------------------
class monitor;
    virtual fifo_if      fif;
    event nextgd;
    mailbox #(transaction) mbx;
    transaction            tr;
    bit exp_full;
    bit exp_empty;
    function new(mailbox #(transaction) mbx);
        tr = new();
        this.mbx = mbx;
    endfunction

    task run();
        integer i;
        forever begin
            @(nextgd);
            @(posedge fif.clk);
            tr.wr           = fif.wr;
            tr.rd           = fif.rd;
            tr.wr_en = fif.wr_en;
            tr.rd_en = fif.rd_en;
            tr.din          = fif.din;
             tr.empty        = fif.empty;
            tr.full         = fif.full;
            tr.overflow     = fif.overflow;
            tr.underflow    = fif.underflow;
            tr.clr_err = fif.clr_err;
            @(posedge fif.clk);
            tr.almost_full  = fif.almost_full;
            tr.almost_empty = fif.almost_empty;
            tr.occupancy = fif.occupancy;
            tr.cnt = fif.cnt;
            exp_empty = (tr.occupancy == 0) ? 1'b1 : 1'b0;
            exp_full  = (tr.occupancy == 16) ? 1'b1 : 1'b0;
            tr.dout = fif.dout;
            mbx.put(tr);
            $display("[MON] -- wr:%0d rd:%0d wr_en: %0d rd_en:%0d din:%0d dout:%0d full:%0d empty:%0d almost_full:%0d almost_empty:%0d overflow:%0d underflow:%0d cnt:%0d occupancy:%0d",
                    tr.wr,tr.rd,tr.wr_en,tr.rd_en,tr.din,
                    tr.dout,exp_full,exp_empty,tr.almost_full,
                    tr.almost_empty,tr.overflow,tr.underflow,tr.cnt,tr.occupancy
                    ); 
        end
  endtask
endclass


                                            // ------------------------------------------------------------
                                            //  Scoreboard  — checks new flags + data integrity unchanged
                                            // ------------------------------------------------------------
class scoreboard;
    mailbox #(transaction) mbx;
    mailbox #(transaction) mbxy;
    transaction            tr;
    transaction t;
    event                  next;
    bit [7:0] din[$];
    bit [7:0] temp;
    int       err = 0;
    function new(mailbox #(transaction) mbx,mailbox #(transaction) mbxy);
        this.mbx = mbx;
        this.mbxy = mbxy;
    endfunction

    task run();
        forever begin
            mbx.get(tr);
            mbxy.get(t);
            if(tr.wr && tr.rd) begin
                din.push_front(tr.din);
                $display("[SCO] RW: DATA WRITTEN : %0d", tr.din);
                temp = din.pop_back();
                if (tr.dout == temp)
                    $display("[SCO] RW: DATA MATCH : %0d", tr.dout);
                else begin
                    $error("[SCO] RW: DATA MISMATCH got:%0d exp:%0d", tr.dout, temp);
                    err++;
                end
                if (tr.almost_full == 1'b1)
                    $display("[SCO] ALMOST FULL asserted");
                if (tr.almost_empty == 1'b1)
                    $display("[SCO] ALMOST EMPTY asserted");
                $display("--------------------------------------");
            end

            // ── Write checks ────────────────────────────────────
            else if (tr.wr == 1'b1) begin
                if (tr.full == 1'b0) begin
                    if(din.size() < 16) begin
                        din.push_front(tr.din);
                    end
                    else begin
                        $error("QUEUE OVERFLOW IN SCOREBOARD");
                        err++;
                    end
                    $display("[SCO] DATA STORED IN QUEUE : %0d", tr.din);
                end else begin
                    $display("[SCO] FIFO IS FULL Write blocked");
                    if (tr.overflow == 1'b1)
                        $display("[SCO] OVERFLOW FLAG OK");
                    else begin
                        $error("[SCO] OVERFLOW FLAG MISSING on full write");
                        err++;
                    end
                end
                if (tr.almost_full == 1'b1)
                $display("[SCO] ALMOST FULL asserted");
                $display("--------------------------------------");
            end

            // ── Read checks ─────────────────────────────────────
            else if (tr.rd == 1'b1) begin
                if (tr.empty == 1'b0) begin
                    if(din.size() > 0) begin
                        temp = din.pop_back();
                    end
                    else begin
                        $error("QUEUE UNDERFLOW IN SCOREBOARD");
                        err++;
                    end
                    if (tr.dout == temp)
                        $display("[SCO] DATA MATCH : %0d", tr.dout);
                    else begin
                        $error("[SCO] DATA MISMATCH  got:%0d  exp:%0d", tr.dout, temp);
                        err++;
                    end
                end else begin
                    $display("[SCO] FIFO IS EMPTY Read blocked");
                    if (tr.underflow == 1'b1)
                        $display("[SCO] UNDERFLOW FLAG OK");
                    else begin
                        $error("[SCO] UNDERFLOW FLAG MISSING on empty read");
                        err++;
                    end
                end 
                if (tr.almost_empty == 1'b1)
                    $display("[SCO] ALMOST EMPTY asserted");
                $display("--------------------------------------");
            end
            -> next;
        end
    endtask
endclass


                                            // ------------------------------------------------------------
                                            //  Coverage  — new coverpoints added for new signals
                                            // ------------------------------------------------------------
// class coverage;
//       virtual fifo_if fif;

//       covergroup c @(posedge fif.clk);
//         option.per_instance = 1;

//         // ── Original coverpoints ──────────────────────────────
//         coverpoint fif.empty {
//             bins empty_l = {0};
//             bins empty_h = {1};
//         }
//         coverpoint fif.full {
//             bins full_l = {0};
//             bins full_h = {1};
//         }
//         coverpoint fif.rst {
//             bins rst_l = {0};
//             bins rst_h = {1};
//         }
//         coverpoint fif.wr {
//             bins wr_l = {0};
//             bins wr_h = {1};
//         }
//         coverpoint fif.rd {
//             bins rd_l = {0};
//             bins rd_h = {1};
//         }
//         coverpoint fif.din {
//             bins lower = {[0:84]};
//             bins mid   = {[85:169]};
//             bins high  = {[170:255]};
//         }
//         coverpoint fif.dout {
//             bins lower = {[0:84]};
//             bins mid   = {[85:169]};
//             bins high  = {[170:255]};
//         }

//         // ── NEW coverpoints ───────────────────────────────────
//         coverpoint fif.almost_full {
//             bins af_l = {0};
//             bins af_h = {1};
//         }
//         coverpoint fif.almost_empty {
//             bins ae_l = {0};
//             bins ae_h = {1};
//         }
//         coverpoint fif.overflow {
//             bins ovf_l = {0};
//             bins ovf_h = {1};
//         }
//         coverpoint fif.underflow {
//             bins udf_l = {0};
//             bins udf_h = {1};
//         }
//         coverpoint fif.clr_err {
//             bins low  = {0};
//             bins high = {1};
//         }
//         coverpoint fif.occupancy {
//             bins empty  = {0};
//             bins middle[] = {[1:14]};
//             bins full = {16};
//         }

//         // ── Original cross coverage ───────────────────────────
//         cross_rst_wr: cross fif.rst, fif.wr {
//           ignore_bins unused_rst = binsof(fif.rst) intersect {1};
//           ignore_bins unused_wr  = binsof(fif.wr)  intersect {0};
//         }
//         cross_rst_rd: cross fif.rst, fif.rd {
//           ignore_bins unused_rst = binsof(fif.rst) intersect {1};
//           ignore_bins unused_rd  = binsof(fif.rd)  intersect {0};
//         }
//         cross_wr_din: cross fif.rst, fif.wr, fif.din {
//           ignore_bins unused_rst = binsof(fif.rst) intersect {1};
//           ignore_bins unused_wr  = binsof(fif.wr)  intersect {0};
//         }
//         cross_rd_dout: cross fif.rst, fif.rd, fif.dout {
//           ignore_bins unused_rst = binsof(fif.rst) intersect {1};
//           ignore_bins unused_rd  = binsof(fif.rd)  intersect {0};
//         }
//         cross_wr_full: cross fif.rst, fif.wr, fif.full {
//           ignore_bins unused_rst  = binsof(fif.rst)  intersect {1};
//           ignore_bins unused_wr   = binsof(fif.wr)   intersect {0};
//           ignore_bins unused_full = binsof(fif.full)  intersect {0};
//         }
//         cross_rd_empty: cross fif.rst, fif.rd, fif.empty {
//           ignore_bins unused_rst   = binsof(fif.rst)   intersect {1};
//           ignore_bins unused_rd    = binsof(fif.rd)    intersect {0};
//           ignore_bins unused_empty = binsof(fif.empty) intersect {0};
//         }

//         // ── NEW cross coverage ────────────────────────────────
//         // write when almost_full — catches pre-full backpressure
//         cross_wr_af: cross fif.wr, fif.almost_full {
//           ignore_bins unused_wr = binsof(fif.wr) intersect {0};
//         }
//         // read when almost_empty — catches pre-empty backpressure
//         cross_rd_ae: cross fif.rd, fif.almost_empty {
//           ignore_bins unused_rd = binsof(fif.rd) intersect {0};
//         }
//         // overflow seen during write
//         cross_wr_ovf: cross fif.wr, fif.overflow {
//           ignore_bins unused_wr = binsof(fif.wr) intersect {0};
//         }
//         // underflow seen during read
//         cross_rd_udf: cross fif.rd, fif.underflow {
//           ignore_bins unused_rd = binsof(fif.rd) intersect {0};
//         }
//         cross_wr_rd : cross fif.wr, fif.rd;
//         cross_full_rw : cross fif.full,fif.wr,fif.rd;
//         cross_empty_rw : cross fif.empty,fif.wr,fif.rd;
//         cross_rst_full :cross fif.rst,fif.full;
//         cross_rst_empty :cross fif.rst,fif.empty;
//       endgroup

//       function new(virtual fifo_if fif);
//         this.fif = fif;
//         c = new();
//       endfunction
// endclass


                                            // ------------------------------------------------------------
                                            //  Environment  — unchanged structure, clr_err wired through
                                            // ------------------------------------------------------------
class environment;
    generator              gen;
    driver                 drv;
    monitor                mon;
    scoreboard             sco;
    //coverage               cov;
    mailbox #(transaction) gdmbx;
    mailbox #(transaction) msmbx;
    mailbox #(transaction) gsmbx;
    event                  nextgs;
    event nextdg;
    virtual fifo_if        fif;

    function new(virtual fifo_if fif);
        gdmbx    = new();
        gsmbx = new();
        gen      = new(gdmbx,gsmbx);
        drv      = new(gdmbx);
        msmbx    = new();
        mon      = new(msmbx);
        sco      = new(msmbx,gsmbx);
        this.fif = fif;
        //cov      = new(this.fif);
        drv.fif  = this.fif;
        mon.fif  = this.fif;
        gen.next = nextgs;
        sco.next = nextgs;
        gen.nextgd = nextdg;
        drv.nextgd = nextdg;
        mon.nextgd = nextdg;
    endfunction

    task pre_test();
        drv.reset();
    endtask

    task test();
        fork
        gen.run();
        drv.run();
        mon.run();
        sco.run();
        join_any
    endtask

    task post_test();
        wait(gen.done.triggered);
        $display("---------------------------------------------");
        $display("Error Count : %0d", sco.err);
        $display("---------------------------------------------");
        #100;
        $finish();
    endtask

    task run();
        pre_test();
        test();
        post_test();
    endtask
endclass


                                            // ------------------------------------------------------------
                                            //  Top-level TB module
                                            //  DUT changed to fifo_top (from fifo_opt_design.sv)
                                            // ------------------------------------------------------------
module tb;
    fifo_if fif ();
        // ── Clock ────────────────────────────────────────────────
    initial fif.clk <= 0;
    always #10 fif.clk <= ~fif.clk;

    // ── DUT: fifo_top from fifo_opt_design.sv ───────────────
    fifo_top dut (
        .clk          (fif.clk     ),
        .rst          (fif.rst         ),
        .wr           (fif.wr          ),
        .rd           (fif.rd          ),
        .clr_err      (fif.clr_err     ),    // NEW
        .din          (fif.din         ),
        .dout         (fif.dout        ),
        .full         (fif.full        ),
        .empty        (fif.empty       ),
        .almost_full  (fif.almost_full ),    // NEW
        .almost_empty (fif.almost_empty),    // NEW
        .overflow     (fif.overflow    ),    // NEW
        .underflow    (fif.underflow   ) ,    // NEW
        .occupancy(fif.occupancy)
    );
    initial begin
        assign fif.wr_en = dut.u_fifo.wr_en;
        assign fif.rd_en = dut.u_fifo.rd_en;
         assign fif.cnt = dut.u_fifo.cnt;
        // assign fif.mem = dut.u_fifo.mem;
    end


    // ── Run environment ──────────────────────────────────────
    environment env;
    initial begin
        env           = new(fif);
        env.gen.count = 400;      // increased from 14 to exercise new flags
        env.run();
    end

        // ── Waveform dump ────────────────────────────────────────
    initial begin
        $dumpfile("dump.vcd");
        $dumpvars;
    end
endmodule







// module tb;
//     fifo_if fif ();
//         // ── Clock ────────────────────────────────────────────────
//     initial fif.clk <= 0;
//     always #10 fif.clk <= ~fif.clk;

//     // ── DUT: fifo_top from fifo_opt_design.sv ───────────────
//     fifo_top dut (
//         .clk          (fif.clk     ),
//         .rst          (fif.rst         ),
//         .wr           (fif.wr          ),
//         .rd           (fif.rd          ),
//         .clr_err      (fif.clr_err     ),    // NEW
//         .din          (fif.din         ),
//         .dout         (fif.dout        ),
//         .full         (fif.full        ),
//         .empty        (fif.empty       ),
//         .almost_full  (fif.almost_full ),    // NEW
//         .almost_empty (fif.almost_empty),    // NEW
//         .overflow     (fif.overflow    ),    // NEW
//         .underflow    (fif.underflow   ) ,    // NEW
//         .occupancy(fif.occupancy)
//     );

//     logic [7:0] temp;


//     initial begin
//         fif.rst     <= 1'b1;
//         fif.rd      <= 1'b0;
//         fif.wr      <= 1'b0;
//         fif.din     <= 8'b0;
//         fif.clr_err <= 1'b0;           // NEW — drive low during reset
//         repeat(5) @(posedge fif.clk);
//         fif.rst <= 1'b0;
//         $display("[DRV] DUT Reset Done");
//         $display("-----------------------------------------");

//         // Write 4 values

//         for(int i=0; i<17; i++) begin
//             @(posedge fif.clk);
//             fif.wr <= 1'b1;
//             fif.din <= $urandom_range(0,255);

//             #10;
//             $display("[DRV] Data Write Din : %0d", fif.din);
//             $display("wr:%0d rd:%0d din:%0d dout:%0d full:%0d empty:%0d almost_full:%0d almost_empty:%0d overflow:%0d underflow:%0d occupancy:%0d",
//                     fif.wr, fif.rd, fif.din, fif.dout,
//                     fif.full, fif.empty,
//                     fif.almost_full, fif.almost_empty,
//                     fif.overflow, fif.underflow,
//                     fif.occupancy);

//             $display("wr_en:%0d rd_en:%0d wptr:%0d rptr:%0d cnt:%0d",
//                     dut.u_fifo.wr_en,
//                     dut.u_fifo.rd_en,
//                     dut.u_fifo.wptr,
//                     dut.u_fifo.rptr,
//                     dut.u_fifo.cnt);

//             $display("------------------------------------------------");
//         end

       
//         // for(int i=0; i<2; i++) begin
//         //     fif.wr <= 1'b0;
//         //     fif.rd <= 1'b1;
//         //     @(posedge fif.clk);

//         //     #10;
//         //     $display("[DRV] Data Read : %0d", fif.dout);

//         //     $display("wr:%0d rd:%0d din:%0d dout:%0d full:%0d empty:%0d almost_full:%0d almost_empty:%0d overflow:%0d underflow:%0d occupancy:%0d",
//         //             fif.wr, fif.rd, fif.din, fif.dout,
//         //             fif.full, fif.empty,
//         //             fif.almost_full, fif.almost_empty,
//         //             fif.overflow, fif.underflow,
//         //             fif.occupancy);

//         //     $display("wr_en:%0d rd_en:%0d wptr:%0d rptr:%0d cnt:%0d",
//         //             dut.u_fifo.wr_en,
//         //             dut.u_fifo.rd_en,
//         //             dut.u_fifo.wptr,
//         //             dut.u_fifo.rptr,
//         //             dut.u_fifo.cnt);

//         //     $display("------------------------------------------------");
//         // end

//         // read write

//         for(int i=0; i<2; i++) begin
//             fif.wr <= 1'b1;
//             fif.rd <= 1'b1;
//             @(posedge fif.clk);
//             fif.din <= $urandom_range(0,255);

//             #10;

//             $display("[DRV] Data Write Din : %0d", fif.din);
//             $display("[DRV] Data Read  : %0d", fif.dout);

//             $display(
//             "wr:%0d rd:%0d din:%0d dout:%0d full:%0d empty:%0d almost_full:%0d almost_empty:%0d overflow:%0d underflow:%0d occupancy:%0d",
//             fif.wr,fif.rd,fif.din,
//             fif.dout,fif.full,fif.empty,fif.almost_full,
//             fif.almost_empty,fif.overflow,fif.underflow,fif.occupancy
//             );
            
//             $display(
//             "wr_en:%0d rd_en:%0d wptr:%0d rptr:%0d cnt:%0d",
//             dut.u_fifo.wr_en,dut.u_fifo.rd_en,
//             dut.u_fifo.wptr,dut.u_fifo.rptr,dut.u_fifo.cnt
//             );

//             $display("------------------------------------------------");

//             end


//         @(posedge fif.clk);
//         $finish();

//     end

//     initial begin
//         $dumpfile("dump.vcd");
//         $dumpvars;
//     end
// endmodule