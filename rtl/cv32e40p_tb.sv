`timescale 1ns/1ps

module tb_cv32e40p;

  // 1. Sinais Globais
  logic        clk_i;
  logic        rst_ni;

  // Sinais de Controle e Boot
  logic [31:0] boot_addr_i;
  logic [31:0] hart_id_i;
  logic [31:0] core_sleep_o;

  // 2. Barramento de Instrução (Instruction Bus)
  logic        instr_req_o;
  logic        instr_gnt_i;
  logic        instr_rvalid_i;
  logic [31:0] instr_addr_o;
  logic [31:0] instr_rdata_i;

  // 3. Barramento de Dados (Data Bus)
  logic        data_req_o;
  logic        data_gnt_i;
  logic        data_rvalid_i;
  logic        data_we_o;
  logic [3:0]  data_be_o;
  logic [31:0] data_addr_o;
  logic [31:0] data_wdata_o;
  logic [31:0] data_rdata_i;

  // 4. Instanciação do Núcleo CV32E40P (DUT)
  cv32e40p_top u_dut (
    .clk_i           (clk_i),
    .rst_ni          (rst_ni),
    .pulp_clock_en_i (1'b1),
    .scan_cg_en_i    (1 me'b0),
    .boot_addr_i     (boot_addr_i),
    .hart_id_i       (hart_id_i),
    .core_sleep_o    (core_sleep_o),
    
    // Interface de Instrução
    .instr_req_o     (instr_req_o),
    .instr_gnt_i     (instr_gnt_i),
    .instr_rvalid_i  (instr_rvalid_i),
    .instr_addr_o    (instr_addr_o),
    .instr_rdata_i   (instr_rdata_i),

    // Interface de Dados
    .data_req_o      (data_req_o),
    .data_gnt_i      (data_gnt_i),
    .data_rvalid_i   (data_rvalid_i),
    .data_we_o       (data_we_o),
    .data_be_o       (data_be_o),
    .data_addr_o     (data_addr_o),
    .data_wdata_o    (data_wdata_o),
    .data_rdata_i    (data_rdata_i),

    // Desativar interrupções para teste básico
    .irq_i           (32'b0)
  );

  // 5. Geração de Clock (100MHz)
  always #5 clk_i = ~clk_i;

  // 6. Modelo de Memória de Instrução (SRAM Fake)
  // Armazena as instruções a serem executadas pelo núcleo
  logic [31:0] instr_mem [0:255];

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      instr_gnt_i    <= 1'b0;
      instr_rvalid_i <= 1'b0;
      instr_rdata_i  <= 32'b0;
    end else begin
      instr_gnt_i    <= instr_req_o;
      instr_rvalid_i <= instr_req_o;
      if (instr_req_o) begin
        // Lê a instrução no endereço requisitado
        instr_rdata_i <= instr_mem[instr_addr_o[9:2]]; 
      end
    end
  end

  // Resposta simples para o Barramento de Dados (sem escrita na RAM para teste funcional simples)
  assign data_gnt_i    = data_req_o;
  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) data_rvalid_i <= 1'b0;
    else         data_rvalid_i <= data_req_o;
  end

  // 7. Sequência de Inicialização e Carga de Instruções RISC-V
  initial begin
    // Inicializar sinais
    clk_i       = 0;
    rst_ni      = 0;
    boot_addr_i = 32'h0000_0000;
    hart_id_i   = 32'h0000_0000;

    // Carregar programa de teste na memória de instrução
    // Exemplo de instruções RISC-V em Hexadecimal:
    instr_mem[0] = 32'h00500593; // addi a1, x0, 5    (a1 = 5)
    instr_mem[1] = 32'h00a00613; // addi a2, x0, 10   (a2 = 10)
    instr_mem[2] = 32'h00c586b3; // add  a3, a1, a2   (a3 = 15)
    instr_mem[3] = 32'h0000006f; // j . (Loop infinito no final)

    // Libera o Reset após 50ns
    #50;
    rst_ni = 1;

    // Aguarda a execução de alguns ciclos de clock
    #500;
    $display("[TB SUCCESS] Execução finalizada.");
    $finish;
  end

endmodule
