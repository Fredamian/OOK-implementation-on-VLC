close all; clear;

addpath(genpath("../../main/model"));

mdo3012 = Mdo3012Analyzer("USB0::0x0699::0x0408::C024549::INSTR");

try
    mdo3012.initiateDefaultConnection();
    disp(['Status da Conexão: ', num2str(mdo3012.isConnected())]);


    N_capturas = 20;    % 20 x 500 bits = 10.000 bits por ponto (resolve BER até 1e-4)

    params = ManchesterOokParameters();
    params.setBitRate(5e6);

    encoder = ManchesterOokEncoder(params);
    decoder = ManchesterOokDecoder(params);

    honScale = 10000 / 10 / params.rxSampleRate;
    mdo3012.setMdoHorizontalScale(honScale);

    % Geração e envio do sinal base (uma única vez)
    bitsTxOrig = randi([0 1], 1, params.recommendedBitNumber);
    txSignal = encoder.generateBaseBandSignal(bitsTxOrig);
    mdo3012.writeSamples(txSignal);
    pause(0.5); % Aguarda o AFG carregar a forma de onda na memória
    
%     lastValidSynch = [];
%     lastValidOmi   = NaN;
%     lastValidVpp   = NaN;

    OMI_cal   = 0.34;
    Vpp_cal   = 1.00;
    Vpp_OMI1  = Vpp_cal / OMI_cal; % 2.9412 Vpp para OMI = 1.0

    OMI_lista = [1.00, 0.80, 0.60, 0.40, 0.25, 0.15, 0.10, 0.06, 0.04, 0.02, 0.015, 0.01];
    ber_lista = zeros(size(OMI_lista));

    for k = 1:length(OMI_lista)
        Vpp_atual = OMI_lista(k) * Vpp_OMI1;
        mdo3012.setAfgAmplitude(Vpp_atual);
        pause(0.1); % aguardar estabilização da nova amplitude no AFG

        totalErros = 0;
        totalBits  = 0;

        for c = 1:N_capturas
            try
                rxSignal = mdo3012.readSamples(2);
                normRxSignal = SignalUtils.normalizeSignal(rxSignal);

                if (txSignal.getSampleRate() ~= normRxSignal.getSampleRate())
                    normRxSignal = SignalUtils.resampleSignalToMatchSampleRate(txSignal, normRxSignal);
                end

                synchSignal = SignalUtils.synchronizeSignals(txSignal, normRxSignal);

                rxSamples = synchSignal.getSamples();
                txSamples = txSignal.getSamples();
                
                % Garante que o quadro capturado tem tamanho suficiente para decodificação
                if length(rxSamples) < length(txSamples) * 0.8
                    continue; % Descarta captura cortada pelo trigger
                end
                
                if length(rxSamples) > length(txSamples)
                    rxSamples = rxSamples(1:length(txSamples));
                    synchSignal.setSamples(rxSamples);
                end

                bitsRx = decoder.decodeBaseBandSignal(synchSignal);

                minLen = min(length(bitsTxOrig), length(bitsRx));
                if minLen > 0
                    totalErros = totalErros + sum(bitsTxOrig(1:minLen) ~= bitsRx(1:minLen));
                    totalBits  = totalBits + minLen;
                    
                    % Salva o último sinal válido para o diagrama de olho
%                     lastValidSynch = synchSignal;
%                     lastValidOmi   = OMI_lista(k);
%                     lastValidVpp   = Vpp_atual;
                end
            catch
                % Descarta captura isolada que perdeu sincronismo no ruído
            end
        end

        if totalBits > 0
            ber_lista(k) = totalErros / totalBits;
            fprintf('OMI = %.3f (%.3f Vpp) | Erros = %d / %d | BER = %.4e\n', ...
                    OMI_lista(k), Vpp_atual, totalErros, totalBits, ber_lista(k));
        else
            ber_lista(k) = 0.5;
            fprintf('OMI = %.3f (%.3f Vpp) | Sem sincronismo -> BER = 0.50\n', ...
                    OMI_lista(k), Vpp_atual);
        end
    end

    % Gráfico BER x OMI
    escalaMinima = 1e-5; % Define o fundo da escala (mude para 1e-6 se usar N_capturas = 2000)
    pisoReal     = 1 / (N_capturas * length(bitsTxOrig));
    ber_plot     = max(ber_lista, max(pisoReal, escalaMinima));

    figure('Color', 'w');
    semilogy(OMI_lista, ber_plot, '-bo', 'LineWidth', 1.5, 'MarkerFaceColor', 'b', 'DisplayName', 'BER Medida');
    hold on;
    yline(1e-3, 'r--', 'LineWidth', 1.2, 'DisplayName', 'Limiar FEC (10^{-3})');
    grid on;
    ylim([escalaMinima 1]);
    yticks([1e-5 1e-4 1e-3 1e-2 1e-1 1]); % Força a exibição de todas as décadas no eixo Y
    xlim([0 max(OMI_lista)]);
    xlabel('Optical Modulation Index (OMI)');
    ylabel('BER');
    title('Desempenho BER \times OMI (Manchester-OOK @ 5 Mbps)');
    legend('Location', 'northeast');
    hold off;


    

    mdo3012.disconnect();
catch ex
    fprintf("Erro durante a execução: %s %s\n", ex.identifier, ex.message);
    for j = 1:numel(ex.stack)
        disp(ex.stack(j));
    end
    mdo3012.disconnect();
end
