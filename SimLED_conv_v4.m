% =========================================================
%  Simulação do sistama UWOC
% =========================================================
%                                         Cristiano Tavares
%                                                Outubro/2026
%
% =========================================================
% v2 05/10/2026 - Limpeza do código
% v3 06/10/2026 - Correção da malha temporal, BER e Eye Diagram
% v4 09/10/2026 - Inclusão da codificação 8b10b
% =========================================================

clc; clear; close all;

% ── Parâmetros do sistema ────────────────────────────────────────────────
sps = 8;                    % Número de amostras por símbolo
M = 2;                      % Modulação binária
m = log2(M);                % Bits por símbolo

usar_8b10b = true;

Rb_info = 1e6;              % Taxa útil de informação   % [bit/s]

% Taxa física transmitida
if usar_8b10b
    Rb_linha = Rb_info * 10/8;
else
    Rb_linha = Rb_info;
end

Rs = Rb_linha/m;            % Taxa de símbolos [símbolos/s]
Ts = 1/Rs;                  % Duração de um símbolo [s]
Bw = Rs;                    % Largura de banda do símbolos 
Fs = sps * Bw;              % Taxa de amostragem
Tsample = 1/Fs;             % Período de amostragem

% Npulsos = 1000;             % Quantidade de pulsos gerados a cada simulação
% Tam_seq = Npulsos*sps;      % Quantidade de amostras para a qtd de puslsos demandada
% N_bits  = Tam_seq/Npulsos;  % Quantidade de bits da sequência

% Quantidade de bits de Informação
N_bits = 1e6;

% Para 8b/10b precisamos de blocos completos de 8 bits
if usar_8b10b && mod(N_bits,8) ~= 0
    error('N_bits deve ser múltiplo de 8 para usar 8b/10b.');
end




% ── Parâmetros do modelo VLC ─────────────────────────────────────────────
SNR_dB = 7;                 % SNR inicial [dB]

R = 0.6;                    % Responsividade

I_bias = 600;               % Corrente de polarização [mA]
I_mod_A = 100;              % Amplitude da modulação [mA]

alpha = 1;

% ── Parâmetros da CIR - Double Gamma ────────────────────────────────────────────────────────
% Coeficientes obtidos pelo Monte Carlo
Dist = 1;
C1 = 1157.594712;
C2 = 470.421869;
C3 = 924.742764;
C4 = 467.304646;

% ── Parâmetros do modelo do LED ────────────────────────────────────────────────────────
Lum_max = 3456.532663;
zeta = 0.377389;
k = 0.719283;


% ==========================================================
%  GERAÇÃO DA CIR EM ALTA RESOLUÇÃO TEMPORAL
% ==========================================================
% Duração da CIR
t_CIR = 1e-9;               % [s]

% Resolução usada somente para representar a Double Gamma
passo_CIR_ns = 0.001;       % [ns]

% Vetor temporal da CIR em nanossegundos
t_h_ns = 0 : passo_CIR_ns : t_CIR*1e9;

% Mesmo vetor em segundos
t_h = t_h_ns * 1e-9;


% ---------------------------------------------------------
% Double Gamma
% ---------------------------------------------------------

h = C1 .* t_h_ns .* exp(-C2 .* t_h_ns) + C3 .* t_h_ns .* exp(-C4 .* t_h_ns);


% ---------------------------------------------------------
% Normalização da CIR
%
% Neste momento estamos analisando somente a dispersão
% temporal do canal.
% ---------------------------------------------------------

h = h / sum(h);

% ==========================================================
%  CRIAÇÃO DA CIR EQUIVALENTE NA TAXA DO SINAL
% ==========================================================

% A CIR possui uma resolução muito mais fina do que o sinal.
%
% Portanto, agrupamos a energia de h dentro de cada intervalo
% temporal correspondente a uma amostra do sinal digital.

num_taps = ceil(t_CIR / Tsample); %verifica quantos Tsample cabe em uma t_CIR

h_eq = zeros(1,num_taps);

for iTap = 1:num_taps

    % Limites temporais deste tap
    t_inicio = (iTap-1)*Tsample;
    t_fim    = iTap*Tsample;

    % Para o último tap incluímos também o último ponto
    if iTap == num_taps
        indices = (t_h >= t_inicio) & (t_h <= t_fim);
    else
        indices = (t_h >= t_inicio) & (t_h < t_fim);
    end

    % Soma da contribuição da CIR neste intervalo
    h_eq(iTap) = sum(h(indices));

end


% Normalização da CIR equivalente
if sum(h_eq) > 0
    h_eq = h_eq / sum(h_eq);
else
    error('A CIR equivalente possui energia zero.');
end

% ==========================================================
%  CURVA DE LUMINÂNCIA DO LED
% ==========================================================
I_LED = linspace(0,2500,500);

Lum = I_LED ./(zeta + (I_LED/Lum_max).^(2*k)).^(1/(2*k));


% ==========================================================
%  SIMULAÇÃO DE TODO SISTEMA
% ==========================================================

%1) Geração de Bits aleatórios
rng(42);
bits_info = randi([0 1],1,N_bits);


% 2) Codificação 8b -> 10b
if usar_8b10b
    [bits_tx, RD_final_TX] = encoder8b10b(bits_info);
else
    bits_tx = bits_info;
end


% 3) CODIFICAÇÃO NRZ BIPOLAR
% bit 0 -> -1 | bit 1 -> +1
niveis = 2*bits_tx - 1;

simb_NRZ_bipolar = rectpulse(niveis,sps); % Conversão bits para símbolos (pulsos)
t = (0:length(simb_NRZ_bipolar)-1)*Tsample; % Vetor de tempo do sinal


% 4) Modulação do LED
I_mod = simb_NRZ_bipolar * I_mod_A;     % Corrente modulante


% 5) Corrente aplicada ao LED
I_fin = I_bias + alpha*I_mod;


% 6) Potência óptica de saída
Lum_fin = I_fin ./ (zeta + (I_fin/Lum_max).^(2*k)).^(1/(2*k));


% 7) Convolução causal entre o sinal óptico e a CIR equivalente
y = filter(h_eq,1,Lum_fin);


% 8) Modelagem de fotodetecção
Ir = R*abs(y).^2;                   % (Pereira, et al.2015)    

% 9) Bloqueio do nível DC
Irb = Ir - mean(Ir);                %retira o valor médio
Irb = Irb / max(abs(Irb));          % Normalização

% 10) Adiciona ruído ao sinal recebido
Ir_ruido = awgn(Irb,SNR_dB,'measured');

% 11) Integra as sps amostras correspondentes a cada símbolo
Ir_ruido_down = intdump(Ir_ruido,sps);

% 12) Decodifica os bits
bits_rx = Ir_ruido_down > 0;

% 13) Cálculo da BER (linha física 8b10b)
[erros_linha,BER_linha] = biterr(bits_tx(:),bits_rx(:));

% 14) Decodificação 10b -> 8b
if usar_8b10b
    [bits_info_rx, simbolos_invalidos] = decoder8b10b(bits_rx);
else
    bits_info_rx = bits_rx;
    simbolos_invalidos = false(1,length(bits_rx));
end


% =========================================================
% Avaliação da decodificação 8b/10b
% ==========================================================

if usar_8b10b
    bits_info_matriz = reshape(bits_info,8,[]).';
    bits_rx_matriz   = reshape(bits_info_rx,8,[]).';

    % Um byte é considerado errado se:
    % 1) o código 10b recebido for inválido
    % OU
    % 2) o byte decodificado for diferente do transmitido

    erro_byte = simbolos_invalidos(:) | ...
                any(bits_info_matriz ~= bits_rx_matriz,2);

    taxa_erro_byte = mean(erro_byte);
else
    taxa_erro_byte = NaN;
end










% ==========================================================
%  PRINTS
% ==========================================================

fprintf('\n');
fprintf('============================================\n');
fprintf('          PARÂMETROS DA SIMULAÇÃO\n');
fprintf('============================================\n');
fprintf('Taxa de símbolos         = %.3f Msimb/s\n',Rs/1e6);
fprintf('Duração do símbolo       = %.3f us\n',Ts*1e6);
fprintf('Amostras por símbolo     = %d\n',sps);
fprintf('Fs                       = %.3f \n',Fs/1e6);
fprintf('Tsample                  = %.3f ns\n',Tsample*1e9);


fprintf('\n');
fprintf('============================================\n');
fprintf('          CODIFICAÇÃO 8b/10b\n');
fprintf('============================================\n');
fprintf('Bits de informação      = %d\n',length(bits_info));
fprintf('Bits transmitidos 10b   = %d\n',length(bits_tx));
fprintf('Bits recebidos 10b      = %d\n',length(bits_rx));
fprintf('Taxa de bits informação = %.3f Mbps\n',Rb_info/1e6);
fprintf('Taxa de bits da linha   = %.3f Mbps\n',Rb_linha/1e6);
fprintf('BER da linha            = %.9f\n',BER_linha);

if usar_8b10b
    fprintf('Símbolos 10b inválidos   = %d\n', ...
        sum(simbolos_invalidos));
    fprintf('Taxa de erro de bytes    = %.9f\n', ...
        taxa_erro_byte);
end

fprintf('\n');
fprintf('============================================\n');
fprintf('          RESPOSTA DO CANAL\n');
fprintf('============================================\n');
fprintf('Distância                = %.0f m\n',Dist);
fprintf('Duração original CIR     = %.3f ns\n',t_CIR*1e9);
fprintf('Passo temporal CIR       = %.4f ns\n',passo_CIR_ns);
fprintf('Amostras CIR original    = %d\n',length(h));
fprintf('Número de taps de h_eq   = %d\n',length(h_eq));

fprintf('\n');
fprintf('============================================\n');
fprintf('                 BER\n');
fprintf('============================================\n');
fprintf('SNR                      = %.2f dB\n',SNR_dB);
fprintf('Bits errados             = %d\n',erros_linha);
fprintf('BER                      = %.9f\n',BER_linha);
fprintf('Símbolos 10b inválidos   = %d\n', sum(simbolos_invalidos));
fprintf('Taxa de erro de bytes    = %.9f\n', taxa_erro_byte);


% ==========================================================
%  GRÁFICOS
% ==========================================================
% Figura 1 - Sinal NRZ gerado ---------------------------------------------

N_bits_plot = 100;
N_plot = N_bits_plot*sps;

figure;
plot(t(1:N_plot)*1e6,simb_NRZ_bipolar(1:N_plot),'LineWidth',1.5);
grid on;
xlabel('Tempo [\mus]');
ylabel('Amplitude');
title('Sinal NRZ Bipolar');

% Figura 2 - Sinal óptico antes e depois do canal -------------------------
figure;
plot(t(1:N_plot)*1e6,Lum_fin(1:N_plot),'LineWidth',1.5);
hold on;
plot(t(1:N_plot)*1e6,y(1:N_plot),'LineWidth',1.5);
grid on;
xlabel('Tempo [\mus]');
ylabel('Luminância');
title('Sinal antes e depois do canal');
legend('Antes do canal','Depois do canal');


% Figura 3 - Sinal recebido com ruído -------------------------------------
figure;
plot(t(1:N_plot)*1e6,Ir_ruido(1:N_plot),'LineWidth',1);
grid on;
xlabel('Tempo [\mus]');
ylabel('Amplitude');
title(['Sinal recebido com ruído - SNR = ',num2str(SNR_dB),' dB']);


% Figura 4 - Curva característica do LED ----------------------------------

figure;
plot(I_LED,Lum,'LineWidth',2);
grid on;
xlabel('Corrente I_{LED} [mA]');
ylabel('Luminância Lum [lux]');
title('Curva de Luminância do LED');
xlim([0 1500]);
ylim([0 2000]);

% Figura 5 - Resposta ao impulso ------------------------------------------
figure;
plot(t_h_ns,h,'LineWidth',2);
grid on;
xlabel('Tempo [ns]');
ylabel('h(t)');
title('Resposta ao Impulso - Double Gamma');

% Figura 6 - Diagrama  de olho
% Utiliza apenas parte do sinal para tornar a geração do gráfico mais rápida

N_simbolos_olho = 200;

N_amostras_olho = N_simbolos_olho*sps;
N_amostras_olho = min(N_amostras_olho,length(Ir_ruido));

sinal_olho = Ir_ruido(1:N_amostras_olho);

figure;
eyediagram(sinal_olho,2*sps);
title(['Diagrama do Olho com Ruído (SNR = ',num2str(SNR_dB),' dB)']);


% Figura 8 - BER x Eb/No - Simulação e Teoria -----------------------------
EbNo_vetor = 0:1:12;            % Eb/No [dB]

BER_sim = zeros(size(EbNo_vetor));
erros_sim = zeros(size(EbNo_vetor));

for kEbNo = 1:length(EbNo_vetor)
    EbNo_dB = EbNo_vetor(kEbNo);

    % ------------------------------------------------------
    % Conversão Eb/N0 -> SNR por amostra
    %
    % Para sinal real:
    %
    % SNR = EbNo + 10log10(bits/símbolo)
    %              - 10log10(amostras/símbolo)
    %              + 3.0103
    % ------------------------------------------------------

    SNR_awgn = EbNo_dB+ 10*log10(m)- 10*log10(sps)+ 3.0103;

    % Adição de ruído
    Ir_ruido_temp = awgn(Irb,SNR_awgn,'measured');

    % Integração e dump
    Ir_down_temp = intdump(Ir_ruido_temp, sps);

    % Decisão
    bits_temp = Ir_down_temp > 0;

    % Cálculo da BER
    [erros_sim(kEbNo), BER_sim(kEbNo)]=biterr(bits_tx(:), bits_temp(:));

end

%BER Teórica
BER_teorico = berawgn(EbNo_vetor, 'pam', M);

%Plotagem do Gráfico BER x EBNO
figure;
semilogy(EbNo_vetor,BER_sim,'bo-','LineWidth', 2,'MarkerSize', 7);
hold on;
semilogy(EbNo_vetor,BER_teorico,'r--','LineWidth', 2);
grid on;
xlabel('E_b/N_0 [dB]');
ylabel('Bit Error Rate - BER');
title('BER: Simulação x Teoria');
legend('Simulação','Teoria - 2-PAM AWGN','Location', 'southwest');



% Figura 9 - BER x SNR - Simulação e Teoria -----------------------------

SNR_vetor = 0:1:12;

BER_SNR_sim = zeros(size(SNR_vetor));

for kSNR = 1:length(SNR_vetor)

    SNR_atual = SNR_vetor(kSNR);

    % Ruído
    Ir_ruido_temp = awgn(Irb, SNR_atual, 'measured');

    % Integração
    Ir_down_temp = intdump(Ir_ruido_temp, sps);

    % Decisão
    bits_temp = Ir_down_temp > 0;

    % BER simulada
    [~, BER_SNR_sim(kSNR)] = biterr(bits_tx(:), bits_temp(:));
end

% BER Teórica
EbNo_equivalente = SNR_vetor + 10*log10(sps)- 3.0103;
BER_SNR_teorico = berawgn(EbNo_equivalente,'pam',M);

figure;

semilogy(SNR_vetor,BER_SNR_sim,'bo-','LineWidth', 2,'MarkerSize', 7);
hold on;
semilogy(SNR_vetor,BER_SNR_teorico,'r--','LineWidth', 2);
grid on;
xlabel('SNR [dB]');
ylabel('Bit Error Rate - BER');
title('BER x SNR: Simulação x Teoria');
legend('Simulação','Teoria - 2-PAM AWGN','Location','southwest');




%% =========================================================
%  ENCODER 8b/10b
% ==========================================================

function [bits10, RD_final] = encoder8b10b(bits8)

    bits8 = double(bits8(:).');

    if mod(length(bits8),8) ~= 0
        error('A quantidade de bits deve ser múltipla de 8.');
    end

    Nbytes = length(bits8)/8;

    bits10 = zeros(1,Nbytes*10);

    % Running Disparity inicial
    RD = -1;

    for n = 1:Nbytes

        % --------------------------------------------------
        % Separa os 8 bits atuais
        % --------------------------------------------------

        bloco8 = bits8((n-1)*8 + (1:8));

        % Converte HGFEDCBA -> valor decimal
        byte = sum(bloco8 .* 2.^(7:-1:0));


        % --------------------------------------------------
        % Codifica byte -> símbolo 10b
        % --------------------------------------------------

        [codigo10, RD] = encoder8b10b_byte(byte,RD);


        % --------------------------------------------------
        % Decimal -> 10 bits
        % --------------------------------------------------

        bits_codigo = inteiro_para_bits(codigo10,10);

        bits10((n-1)*10 + (1:10)) = bits_codigo;

    end

    RD_final = RD;

end


%% =========================================================
%  CODIFICA UM BYTE 8b -> 10b
% ==========================================================

function [codigo10,RD_out] = encoder8b10b_byte(byte,RD_in)

    persistent tabela6_neg tabela6_pos
    persistent tabela4_neg tabela4_pos

    if isempty(tabela6_neg)

        % --------------------------------------------------
        % Tabela 5b/6b - RD negativo
        % x = 0 ... 31
        % --------------------------------------------------

        tabela6_neg = bin2dec({ ...
            '100111'; '011101'; '101101'; '110001'; ...
            '110101'; '101001'; '011001'; '111000'; ...
            '111001'; '100101'; '010101'; '110100'; ...
            '001101'; '101100'; '011100'; '010111'; ...
            '011011'; '100011'; '010011'; '110010'; ...
            '001011'; '101010'; '011010'; '111010'; ...
            '110011'; '100110'; '010110'; '110110'; ...
            '001110'; '101110'; '011110'; '101011'});


        % --------------------------------------------------
        % Tabela 5b/6b - RD positivo
        % --------------------------------------------------

        tabela6_pos = bin2dec({ ...
            '011000'; '100010'; '010010'; '110001'; ...
            '001010'; '101001'; '011001'; '000111'; ...
            '000110'; '100101'; '010101'; '110100'; ...
            '001101'; '101100'; '011100'; '101000'; ...
            '100100'; '100011'; '010011'; '110010'; ...
            '001011'; '101010'; '011010'; '000101'; ...
            '001100'; '100110'; '010110'; '001001'; ...
            '001110'; '010001'; '100001'; '010100'});


        % --------------------------------------------------
        % Tabela 3b/4b - códigos primários
        % y = 0 ... 7
        % --------------------------------------------------

        tabela4_neg = bin2dec({ ...
            '1011'; ...
            '1001'; ...
            '0101'; ...
            '1100'; ...
            '1101'; ...
            '1010'; ...
            '0110'; ...
            '1110'});

        tabela4_pos = bin2dec({ ...
            '0100'; ...
            '1001'; ...
            '0101'; ...
            '0011'; ...
            '0010'; ...
            '1010'; ...
            '0110'; ...
            '0001'});

    end


    % ======================================================
    % Divide HGFEDCBA em:
    %
    % x = EDCBA -> 5 bits
    % y = HGF   -> 3 bits
    % ======================================================

    x = mod(byte,32);
    y = floor(byte/32);


    % ======================================================
    % 5b -> 6b
    % ======================================================

    if RD_in == -1

        codigo6 = tabela6_neg(x+1);

    else

        codigo6 = tabela6_pos(x+1);

    end


    % Atualiza Running Disparity
    RD = atualiza_RD(RD_in,codigo6,6);


    % ======================================================
    % 3b -> 4b
    % ======================================================

    % Caso especial D.x.A7
    usa_A7 = ...
        (y == 7) && ...
       ((RD == -1 && ismember(x,[17 18 20])) || ...
        (RD ==  1 && ismember(x,[11 13 14])));


    if usa_A7

        if RD == -1

            codigo4 = bin2dec('0111');

        else

            codigo4 = bin2dec('1000');

        end

    else

        if RD == -1

            codigo4 = tabela4_neg(y+1);

        else

            codigo4 = tabela4_pos(y+1);

        end

    end


    RD_out = atualiza_RD(RD,codigo4,4);


    % ======================================================
    % Junta os dois grupos:
    %
    % abcdei fghj
    %
    % 6 bits + 4 bits = 10 bits
    % ======================================================

    codigo10 = codigo6*16 + codigo4;

end


%% =========================================================
%  DECODER 10b/8b
% ==========================================================

function [bits8,invalidos] = decoder8b10b(bits10)

    bits10 = double(bits10(:).');

    if mod(length(bits10),10) ~= 0
        error('A quantidade recebida deve ser múltipla de 10.');
    end

    Nsimbolos = length(bits10)/10;

    bits8 = zeros(1,Nsimbolos*8);

    invalidos = false(1,Nsimbolos);


    % ------------------------------------------------------
    % Criação das tabelas inversas
    % ------------------------------------------------------

    persistent tabela_decode tabela_RD

    if isempty(tabela_decode)

        % Linha 1 -> RD = -1
        % Linha 2 -> RD = +1

        tabela_decode = -ones(2,1024);

        tabela_RD = zeros(2,1024);


        for byte = 0:255

            % RD = -1

            [codigo,RDnovo] = ...
                encoder8b10b_byte(byte,-1);

            tabela_decode(1,codigo+1) = byte;

            tabela_RD(1,codigo+1) = RDnovo;


            % RD = +1

            [codigo,RDnovo] = ...
                encoder8b10b_byte(byte,+1);

            tabela_decode(2,codigo+1) = byte;

            tabela_RD(2,codigo+1) = RDnovo;

        end

    end


    % Running disparity inicial
    RD = -1;


    for n = 1:Nsimbolos

        bloco10 = ...
            bits10((n-1)*10 + (1:10));


        codigo10 = ...
            sum(bloco10 .* 2.^(9:-1:0));


        if RD == -1
            linha = 1;
        else
            linha = 2;
        end


        byte = ...
            tabela_decode(linha,codigo10+1);


        % --------------------------------------------------
        % Código inválido
        % --------------------------------------------------

        if byte < 0

            invalidos(n) = true;

            % Mantemos o RD anterior
            % Os 8 bits de saída ficam zerados

        else

            bits8((n-1)*8 + (1:8)) = ...
                inteiro_para_bits(byte,8);

            RD = tabela_RD(linha,codigo10+1);

        end

    end

end


%% =========================================================
%  ATUALIZA RUNNING DISPARITY
% ==========================================================

function RD_out = atualiza_RD(RD_in,codigo,Nbits)

    bits = inteiro_para_bits(codigo,Nbits);

    numero_uns = sum(bits);

    numero_zeros = Nbits - numero_uns;

    disparidade = numero_uns - numero_zeros;


    if disparidade == 0

        RD_out = RD_in;

    else

        RD_out = -RD_in;

    end

end


%==========================================================
%  CONVERSÃO INTEIRO -> BITS MSB PRIMEIRO
% ==========================================================

function bits = inteiro_para_bits(valor,Nbits)

    bits = double( ...
        bitget(uint16(valor),Nbits:-1:1) ...
        );

end




% ==========================================================
%  REFERÊNCIAS
% ==========================================================
% H. Camporez et al., "AI-Driven Enhancements for Handover in Visible Light Communication Systems," in Journal of Lightwave Technology, vol. 42, no. 23, pp. 8191-8202, 1 Dec.1, 2024, doi: 10.1109/JLT.2024.3430188.
% E. d. V. Pereira, H. R. d. O. Rocha, R. B. Nunes, M. E. V. Segatto and J. A. L. Silva, "Impact of Optical Power in the Guard-Band Reduction of an Optimized DDO-OFDM System," in Journal of Lightwave Technology, vol. 33, no. 23, pp. 4717-4725, 1 Dec.1, 2015, doi: 10.1109/JLT.2015.2481085.
% PROAKIS, John G.; SALEHI, Masoud. Digital Communications. 5. ed. McGraw-Hill, 2008.