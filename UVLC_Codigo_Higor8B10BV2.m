clc; close all; clear;


addpath(genpath("../../main/model"));


mdo3012 = Mdo3012Analyzer("USB0::0x0699::0x0408::C024549::INSTR");

try
    mdo3012.initiateDefaultConnection();
    disp(['Status da Conexão: ', num2str(mdo3012.isConnected())]);
    
    params = C8b10bOokParameters();
    % params.setBitRate(1000e3);
    
    encoder = C8b10bOokEncoder(params);
    decoder = C8b10bOokDecoder(params);

    honScale = 10000 / 10 / params.rxSampleRate;
    mdo3012.setMdoHorizontalScale(honScale);
    
    % geracao de bits
    bits_info = randi([0 1], 1, params.recommendedBitNumber); 
    
    tx_signal = encoder.generateBaseBandSignal(bits_info);
%     txSignal = encoder.generateBaseBandSignal(bits_info);
    tx_signal.plotTimeDomainAsNewFigure("sent signal");
    
    % 4. Transmissão e Recepção Física
    mdo3012.writeSamples(tx_signal);
    rxSignal = mdo3012.readSamples(2);

    % 5. Normalização e Reamostragem
    normRxSignal = SignalUtils.normalizeSignal(rxSignal);
    
    if (tx_signal.getSampleRate() ~= normRxSignal.getSampleRate())
        normRxSignal = SignalUtils.resampleSignalToMatchSampleRate(tx_signal, normRxSignal);
    end
    
    normRxSignal.plotTimeDomainAsNewFigure("Norm Received Signal");
    
    % 6. Sincronização
    synchSignal = SignalUtils.synchronizeSignals(tx_signal, normRxSignal);
    synchSignal.plotTimeDomainAsNewFigure("Sync Signal");

    % 8. Decodificação Manchester (MÉTODO CORRIGIDO)
    rxSamples = normRxSignal.getSamples();
    txSamples = tx_signal.getSamples();
    
    if length(rxSamples) > length(txSamples)
        rxSamples = rxSamples(1:length(txSamples));
        synchSignal.setSamples(rxSamples);
    end
    
    bitsRx = decoder.decodeBaseBandSignal(synchSignal);

    % Trunca vetores para comparar o mesmo número de bits
    minLen = min(length(bits_info), length(bitsRx));
    bits_info_clean = bits_info(1:minLen);
    bits_info_rx_clean = bitsRx(1:minLen);

    % 9. Métrica de Desempenho
    numBitErrors = sum(bits_info_clean ~= bits_info_rx_clean);
    ber = numBitErrors / minLen;
    
    % BER
    rx_samples = synchSignal.getSamples();
    sps = params.resampleFactor;
    
    % Coleta a amostra central de cada símbolo
    num_symbols = floor(length(rx_samples) / sps);
    rx_matrix = reshape(rx_samples(1:num_symbols * sps), sps, num_symbols);
    center_samples = rx_matrix(round(sps / 2), :);
    
    % Separa os níveis lógicos '1' e '0' com base na média
    v_th = mean(center_samples);
    samples_1 = center_samples(center_samples > v_th);
    samples_0 = center_samples(center_samples <= v_th);
    
    % Estatísticas dos níveis (Média e Desvio Padrão)
    mu_1 = mean(samples_1); sigma_1 = std(samples_1);
    mu_0 = mean(samples_0); sigma_0 = std(samples_0);
    
    % Cálculo do Fator Q e da BER estimada (Equações 3.10 e 3.11)
    q_factor = (mu_1 - mu_0) / (sigma_1 + sigma_0);
    ber_estimated = 0.5 * erfc(q_factor / sqrt(2));
    
    fprintf('\n================ RESULTADOS ================\n');
    fprintf('Taxa de Bits Configurada : %.1f kbps\n', params.bitRate);
    fprintf('Bits Analisados          : %d bits\n', minLen);
    fprintf('Erros de Bit             : %d\n', numBitErrors);
    fprintf('BER                      : %.4e (%.2f%%)\n', ber, ber * 100);
    fprintf('BER Estimada (Q-Factor): %.4e\n', ber_estimated);
    fprintf('(Q-Factor): %.4e\n', q_factor);
    fprintf('============================================\n');

    % Visualização dos Sinais no Tempo
%     figure('Name', 'Validação Manchester OOK');
%     subplot(2,1,1);
%     plot(txSignal.getTimes(), txSignal.getSamples(), 'b', 'LineWidth', 1.2);
%     title('Sinal Transmitido (Manchester Tx)');
%     xlabel('Tempo (s)'); ylabel('Amplitude'); grid on;
% 
%     subplot(2,1,2);
%     plot(synchSignal.getTimes(), synchSignal.getSamples(), 'r', 'LineWidth', 1.2);
%     title('Sinal Recebido Sincronizado (Rx)');
%     xlabel('Tempo (s)'); ylabel('Amplitude'); grid on;

    % Diagrama de Olho
    nsamp = params.resampleFactor;
    eyediagram(synchSignal.getSamples(), round(2 * nsamp));
    
%     title('Diagrama de Olho - Canal Óptico Manchester Real');
%     
%     save('Teste_1_m_AFG_3p0_B2B.mat','rxSamples','txSamples');
%     
%     savefig('eyediagram_Teste_1_m_AFG_3p0_B2B.fig');
    
    mdo3012.disconnect();

catch ex
    fprintf("Erro durante a execução: %s %s\n", ex.identifier, ex.message);
    for j = 1:numel(ex.stack)
        disp(ex.stack(j));
    end
    mdo3012.disconnect();
end

% Pulse width > limit

% limite 1.0000us
