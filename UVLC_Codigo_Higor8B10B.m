clc; close all; clear;


addpath(genpath("../../main/model"));


mdo3012 = Mdo3012Analyzer("USB0::0x0699::0x0408::C024549::INSTR");

try
    mdo3012.initiateDefaultConnection();
    disp(['Status da Conexão: ', num2str(mdo3012.isConnected())]);
    
    params = ManchesterOokParameters();
    
    % Params
    params.setBitRate(1000e3);
    usar_8b10b = true;
    
    encoder = ManchesterOokEncoder(params);
    decoder = ManchesterOokDecoder(params);

    honScale = 10000 / 10 / params.rxSampleRate;
    mdo3012.setMdoHorizontalScale(honScale);
    
    % geracao de bits
    bits_info = randi([0 1], 1, 480); % params.recommendedBitNumber
    
    if usar_8b10b
        [bits_tx, RD_final_TX] = encoder8b10b(bits_info);
    else
        bits_tx = bits_info;
    end
    
    txSignal = encoder.generateBaseBandSignal(bits_tx);
    txSignal.plotTimeDomainAsNewFigure("sent signal");
    
    % 4. Transmissão e Recepção Física
    mdo3012.writeSamples(txSignal);
    rxSignal = mdo3012.readSamples(2);

    % 5. Normalização e Reamostragem
    normRxSignal = SignalUtils.normalizeSignal(rxSignal);
    
    if (txSignal.getSampleRate() ~= normRxSignal.getSampleRate())
        normRxSignal = SignalUtils.resampleSignalToMatchSampleRate(txSignal, normRxSignal);
    end
    
    normRxSignal.plotTimeDomainAsNewFigure("Norm Received Signal");
    
    % 6. Sincronização
    synchSignal = SignalUtils.synchronizeSignals(txSignal, normRxSignal);
    synchSignal.plotTimeDomainAsNewFigure("Sync Signal");
    
%     [Y_PULSE,y_pulse_tf,f,df] = Analisador_Espectro(synchSignal.getSamples(),params);
%     figure
%     plot(f,fftshift(db(abs(Y_PULSE))))
%     title('Espectro y_pulse')

    % 8. Decodificação Manchester (MÉTODO CORRIGIDO)
    rxSamples = synchSignal.getSamples();
    txSamples = txSignal.getSamples();
    
    if length(rxSamples) > length(txSamples)
        rxSamples = rxSamples(1:length(txSamples));
        synchSignal.setSamples(rxSamples);
    end
    
    bitsRx = decoder.decodeBaseBandSignal(synchSignal);
    
    % 8b10b decode
    if usar_8b10b
        [bits_info_rx, simbolos_invalidos] = decoder8b10b(bitsRx);
    else
        bits_info_rx = bitsRx;
        simbolos_invalidos = false(1,length(bitsRx));
    end

%     % 7. Ajuste de tamanho de amostras (evita erro no reshape do decoder)
%     rxSamples = synchSignal.getSamples();
%     txSamples = txSignal.getSamples();
%     
%     if length(rxSamples) > length(txSamples)
%         rxSamples = rxSamples(1:length(txSamples));
%         synchSignal.setSamples(rxSamples);
%     end

    % TODO EOP e Q Factor
    
    % Trunca vetores para comparar o mesmo número de bits
    minLen = min(length(bits_tx), length(bitsRx));
    bits_info_clean = bits_tx(1:minLen);
    bits_info_rx_clean = bitsRx(1:minLen);

    % 9. Métrica de Desempenho
    numBitErrors = sum(bits_info_clean ~= bits_info_rx_clean);
    ber = numBitErrors / minLen;

    fprintf('\n================ RESULTADOS ================\n');
    fprintf('Taxa de Bits Configurada : %.1f kbps\n', params.bitRate / 1e3);
    fprintf('Bits Analisados          : %d bits\n', minLen);
    fprintf('Erros de Bit             : %d\n', numBitErrors);
    fprintf('BER                      : %.4e (%.2f%%)\n', ber, ber * 100);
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
    save('Teste_1_m_AFG_3p0_B2B.mat','rxSamples','txSamples');
    
    savefig('eyediagram_Teste_1_m_AFG_3p0_B2B.fig');
    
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
