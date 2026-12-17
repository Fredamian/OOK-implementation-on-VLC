clc; close all;

addpath(genpath("../../main/model"));

% mdo3012 = Mdo3012Analyzer("USB::0x0699::0x0408::C024642::INSTR");
mdo3012 = Mdo3012Analyzer("USB0::0x0699::0x0408::C024549::INSTR");

try
    mdo3012.initiateDefaultConnection();
    
    % Checking connection
    disp(mdo3012.isConnected());
    
    % Geração do sinal (Dados de Entrada)
    M  = 2;            % Nível de modulação (Amplitudes do OOK - NRZ)
    sps = 8;         % Upsampling factor - Fator de superamostragem para transmissão
    N_rec = 10e3;      % Qtd de amostras enviadas pelo osciloscopio
        
    usar_8b10b = true;

    Rb_info = 0.5e6;              % Taxa útil de informação   % [bit/s]

    % Taxa física transmitida
    if usar_8b10b
        Rb_linha = Rb_info * 10/8;
    else
        Rb_linha = Rb_info;
    end

    % Dados calculados
    Tb = 1/Rb_linha;         % Duração de cada bit 
    Rs = Rb_linha/log2(M);   % Taxa de símbolos  
    Bw = Rs;           % Largura de banda para pulso retangular
    Bw_d = 5*Bw;       % Pegar as harmonicas que compoem o sinal
    Fs = sps*Bw_d;      % 10x devido a Nyquist
    Tsample = 1/Fs;             % Período de amostragem
%     N_t = 0.5*N_rec;   % Qtd de amostras máxima para o sinal a ser transmitido
%     N_bits = floor(N_t/nsamp); % Qtd de bits do bitstream
%     tf = N_t/Fs;       % Duração do sinal
%     ta = tf/(N_t-1);   % Periodo de amostragem
%     
%     % Geração do vetor tempo (Transmissão)
%     t = 0:ta:(N_t-1)*ta;
% 
%     % Geração da sequencia de bits (bitstream)
%     x = randi([0 1], 1, N_bits);
% 
%     % Geração dos símbolos (pulsos retangulares)
%     x_pulse = rectpulse(x, nsamp); 
    
    N_bits = 1e6;

    %1) Geração de Bits aleatórios
    rng(42);
    bits_info = randi([1 1],1,N_bits);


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



    % Criando objeto da classe Sinal
    signalIn = Signal(simb_NRZ_bipolar, t, Fs);
    signalIn.plotTimeDomainAsNewFigure("sent signal");
    
    % Sending the signal
    mdo3012.writeSamples(signalIn);
   
    % Lê o sinal do osciloscópio
    receivedSig = mdo3012.readSamples(2); 
    
    % normaliza amplitude do sinal recebido
    normSig = SignalUtils.normalizeSignal(receivedSig); 
    
    % extrai o vetor numerico de amostras do sinal recebido
    signal0 = receivedSig.getSamples();
    
    % encontrar o indice da primeira amostra onde o sinal fica positivo
    indice_0 = find(signal0(1:end-1) .* signal0(2:end) < 0, 1);
    if isempty(indice_0)
        indice_0 = 1; % Evita erro caso não encontre cruzamento por zero
    end
    
    % deslocar o vetor para alinhar o inicio do sinal com a primeira amostra 
    signal0_rolled = circshift(signal0, -indice_0);
    
    Fs_real_rec = receivedSig.getSampleRate(); % Taxa real capturada
    
    oversample_factor = round(Fs_real_rec * Tb); % Quantas amostras o osciloscópio usou por bit
    %oversample_factor = 16;
    
    % Garante que o vetor seja múltiplo exato do oversample_factor para o reshape
    num_complete_bits = floor(length(signal0_rolled) / oversample_factor);
    signal0_truncated = signal0_rolled(1 : num_complete_bits * oversample_factor);
    
    % Transformação para matriz (cada coluna = amostras de 1 bit)
    reshaped_signal = reshape(signal0_truncated, oversample_factor, []); 
    
    % Média de cada coluna
    mean_of_columns = mean(reshaped_signal);
    
    % Tomada de decisão: se for > 0 vira 1, caso contrário vira 0
    bits_out = double(mean_of_columns > 0);
    
    % Como pulamos o primeiro bit devido ao deslocamento/atraso, ajustamos os comprimentos
    max_compare_length = min(length(x), length(bits_out));
    
    x_compare = x(1:max_compare_length);
    bits_out_compare = bits_out(1:max_compare_length);
    
    % pulando o primeiro bit por segurança de sincronismo)
    diferenca = double(x_compare(2:end) ~= bits_out_compare(2:end));
    
    % Quantidade de erros pelo total de bits testados
    BER = sum(diferenca) / length(diferenca)
    
    normSig.plotTimeDomainAsNewFigure("norm received signal");
    
    % taxas idênticas
    signalIn.setSampleRate(Fs_real_rec);
    
    signalOut = SignalUtils.synchronizeSignals(signalIn, normSig);
    signalOut.plotTimeDomainAsNewFigure("sych signal");
        
    mdo3012.disconnect();
    disp('Procedimento finalizado com sucesso.');
    
catch ex
    fprintf("%s %s\n", ex.identifier, ex.message)
    for j = 1:numel(ex.stack)
        disp(ex.stack(j))
    end
    mdo3012.disconnect();
end