% levantar curva para um Bias para ver OMI

clc; clear; close all;
addpath(genpath("../../main/model"));


mdo3012 = Mdo3012Analyzer("USB0::0x0699::0x0408::C024549::INSTR");
try
    mdo3012.initiateDefaultConnection();
    disp(['Status da Conexão: ', num2str(mdo3012.isConnected())]);
    
%     % calcula OMI
%     OMI_cal     = 0.34;   % OMI medido com 1 Vpp
%     Vpp_cal     = 1.00;   % Amplitude padrão
%     OMI_alvo    = 0.4;    % 0.1 < OMI < 1  

%     % calculando valor OMI
%     Vpp_alvo = Vpp_cal * (OMI_alvo / OMI_cal);   

    mdo3012.setAfgAmplitude(1.5);
    
    params = ManchesterOokParameters();
    
    params.setBitRate(1e6);
    
    encoder = ManchesterOokEncoder(params);
    decoder = ManchesterOokDecoder(params);
    
    honScale = 10000 / 10 / params.rxSampleRate;
    mdo3012.setMdoHorizontalScale(honScale);
    
    % geracao de bits
%      bitsTx = pulstran([0 1], 1, params.recommendedBitNumber);
    bitsTx = randi([0 1], 1, params.recommendedBitNumber);
    
    txSignal = encoder.generateBaseBandSignal(bitsTx);
    
    txSignal.plotTimeDomainAsNewFigure("sent signal");
    
    mdo3012.writeSamples(txSignal);
    
    rxSignal = mdo3012.readSamples(1);

    % normalização e reamostragem
    normRxSignal = SignalUtils.normalizeSignal(rxSignal);
    normRxSignal.plotTimeDomainAsNewFigure("Norm Received Signal");
    
    if (txSignal.getSampleRate() ~= normRxSignal.getSampleRate())
        normRxSignal = SignalUtils.resampleSignalToMatchSampleRate(txSignal, normRxSignal);
    end

    % sincronização
    synchSignal = SignalUtils.synchronizeSignals(txSignal, normRxSignal);
    synchSignal.plotTimeDomainAsNewFigure("Sync Signal");
    
    % ajuste de tamanho de amostras (evita erro no reshape do decoder)
    rxSamples = synchSignal.getSamples();
    txSamples = txSignal.getSamples();
    
    if length(rxSamples) > length(txSamples)
        rxSamples = rxSamples(1:length(txSamples));
        synchSignal.setSamples(rxSamples);
    end

    % decodificação Manchester 
    bitsRx = decoder.decodeBaseBandSignal(synchSignal);

    % trunca vetores para comparar o mesmo número de bits
    minLen = min(length(bitsTx), length(bitsRx));
    bitsTx = bitsTx(1:minLen);
    bitsRx = bitsRx(1:minLen);

    % metrica de desempenho
    numBitErrors = sum(bitsTx ~= bitsRx);
    ber = numBitErrors / minLen;

    fprintf('\n================ RESULTADOS ================\n');
    fprintf('Taxa de Bits Configurada : %.1f kbps\n', params.bitRate / 1e3);
    fprintf('Bits Analisados          : %d bits\n', minLen);
    fprintf('Erros de Bit             : %d\n', numBitErrors);
    fprintf('BER                      : %.4e (%.2f%%)\n', ber, ber * 100);
    fprintf('============================================\n');
    

    % ======================== Diagrama de Olho ========================
    samplesPerSymbol = round(params.resampleFactor / 2);
    numSymbolsPerSegment = 2;

    % xtração dos segmentos via objeto synchSignal
    eyeSegments = EyeDiagramUtils.getSegments(synchSignal, samplesPerSymbol, numSymbolsPerSegment);
    
    segmentLength = size(eyeSegments, 2);
    t = linspace(0, numSymbolsPerSegment, segmentLength);

    hFig = figure('Color', [0.0902 0.0902 0.0902]);
    ax = axes('Parent', hFig, 'Color', [0.1216 0.1216 0.1216], 'XColor', [0.9 0.9 0.9], 'YColor', [0.9 0.9 0.9]);
    hold(ax, 'on');
    
    nBinsX   = 400;
    nBinsY   = 300;
    upFactor = 64;

    plotEyeDensity(ax, t, eyeSegments, nBinsX, nBinsY, upFactor);
    plot(ax, t, eyeSegments', 'Color', [0.93 0.69 0.13 0.12], 'LineWidth', 0.5);
    xlabel(ax, 'Time (Simbols)');
    ylabel(ax, 'Amplitude');
    title(ax, 'Eye Diagram - Density Map', 'Color', [0.9 0.9 0.9]);
    grid(ax, 'on');
    ax.GridColor = [0.4 0.4 0.4];
    ax.GridAlpha = 0.3;
    hold(ax, 'off');
    
    % plot de SNR/OMI
        
%     save('resultados_aquario_agua_0p4m/Teste_Aqua_0p41_m_AFG_3p0_400mA.mat','rxSamples','txSamples');
%     
%     savefig('resultados_aquario_agua_0p4m/eyediagram_Teste_Aqua_0p41_m_AFG_3p0_400mA.fig');
%     ]
    mdo3012.disconnect();
catch ex
    fprintf("Erro durante a execução: %s %s\n", ex.identifier, ex.message);
    for j = 1:numel(ex.stack)
        disp(ex.stack(j));
    end
    mdo3012.disconnect();
end




% exported plot function from diagrama_olho_densidade.m
function plotEyeDensity(ax, t, segments, nBinsX, nBinsY, upFactor)
% Constrói o histograma 2D dos traços e exibe como mapa de densidade contínuo no eixo (ax).

    if nargin < 4 || isempty(nBinsX), nBinsX = 400; end
    if nargin < 5 || isempty(nBinsY), nBinsY = 300; end
    
    nSeg = size(segments, 1);
    segmentLength = numel(t);
    
    if nSeg == 0 || isempty(segments)
        warning('A matriz de segmentos está vazia.');
        return;
    end

    % 1. Garantir um upFactor elevado para eliminar falhas entre píxeis
    minUpFactor = ceil(5 * nBinsX / max(segmentLength - 1, 1));
    if nargin < 6 || isempty(upFactor) || upFactor < minUpFactor
        upFactor = max(minUpFactor, 64);
    end

    % 2. Interpolação densa no tempo
    tFine = linspace(t(1), t(end), (segmentLength - 1) * upFactor + 1);
    yFine = interp1(t(:), segments.', tFine(:), 'linear');   % [nFine x nSeg]

    % 3. Limites de amplitude de segurança
    yMax = 1.05 * max(abs(yFine(:)));
    if yMax == 0 || isnan(yMax), yMax = 1.0; end

    % 4. Mapeamento de coordenadas para os índices da matriz do histograma
    xIdxVec = round((tFine(:) - t(1)) / (t(end) - t(1)) * (nBinsX - 1)) + 1;
    xIdx = repmat(xIdxVec, 1, nSeg);
    yIdx = round((yFine + yMax) / (2 * yMax) * (nBinsY - 1)) + 1;

    % Limitadores de índice (Clamping)
    xIdx = min(max(xIdx, 1), nBinsX);
    yIdx = min(max(yIdx, 1), nBinsY);

    % Remoção de valores inválidos (NaN)
    validMask = ~isnan(xIdx(:)) & ~isnan(yIdx(:));
    xIdxValid = xIdx(validMask);
    yIdxValid = yIdx(validMask);

    % 5. Acumulação 2D (Histograma)
    H = accumarray([yIdxValid xIdxValid], 1, [nBinsY nBinsX]);

    % 6. Suavização Gaussiana 2D (Kernel 5x5 calibrado)
    sigma = 1.0;
    [gx, gy] = meshgrid(-2:2, -2:2);
    g = exp(-(gx.^2 + gy.^2) / (2 * sigma^2));
    g = g / sum(g(:));
    H = conv2(H, g, 'same');

    % 7. Normalização Logarítmica
    Hn = log10(1 + H);
    maxHn = max(Hn(:));
    if maxHn > 0
        Hn = Hn / maxHn;
    end

    xC = linspace(t(1), t(end), nBinsX);
    yC = linspace(-yMax, yMax, nBinsY);

    % 8. Renderização no eixo especificado
    hImg = imagesc(ax, xC, yC, Hn);
    set(hImg, 'AlphaData', Hn > 0.01);   % Transparência no fundo sem sinal
    axis(ax, 'xy');

    colormap(ax, jet(256));
    cb = colorbar(ax);
    cb.Label.String = 'Relative Density (log)';
    cb.Color = [0.9 0.9 0.9];

    xlim(ax, [t(1) t(end)]);
    ylim(ax, [-yMax yMax]);
end




























    


    
%     % =========================================================================
%     % 10. SIMULAÇÃO MONTE CARLO: CURVA Eb/N0 vs. BER (AWGN)
%     % =========================================================================
%     Eb_N0_dB = 0:1:12;                   % Faixa de varredura em dB
%     simBer = zeros(size(Eb_N0_dB));      % Vetor para guardar as BERs simuladas
%     
%     txSamples = txSignal.getSamples();
%     samplesPerBit = params.rxSampleRate / params.bitRate;
%     
%     % Potência média do sinal transmitido
%     p_avg = mean(txSamples.^2);
% 
%     % Loop de simulação Monte Carlo por nível de ruído
%     for ii = 1:length(Eb_N0_dB)
%         ebn0_lin = 10^(Eb_N0_dB(ii) / 10);
%         
%         % Cálculo do desvio padrão do ruído AWGN (Corrigido)
%         sigma = sqrt((p_avg * samplesPerBit) / (2 * ebn0_lin));
%         
%         % Adição de ruído AWGN ao sinal transmitido
%         noisySamples = txSamples + sigma * randn(size(txSamples));
%         
%         % Atualiza as amostras no objeto de sinal sincronizado
%         synchSignal.setSamples(noisySamples);
%         
%         % Decodificação do sinal ruidoso
%         bitsRxSim = decoder.decodeBaseBandSignal(synchSignal);
%         
%         % Cálculo da BER da iteração
%         minL = min(length(bitsTx), length(bitsRxSim));
%         simBer(ii) = sum(bitsTx(1:minL) ~= bitsRxSim(1:minL)) / minL;
%     end
% 
%     % --- BER Teórica para Manchester OOK (Corrigida) ---
%     ebn0_vec_lin = 10.^(Eb_N0_dB / 10);
%     theoryBer = 0.5 * erfc(sqrt(ebn0_vec_lin / 2));
% 
%     % Substitui zeros por NaN para evitar falhas no gráfico logarítmico (semilogy)
%     simBerPlot = simBer;
%     simBerPlot(simBerPlot == 0) = NaN;
% 
%     % =========================================================================
%     % 11. PLOTAGEM DO GRÁFICO Eb/N0 x BER
%     % =========================================================================
%     figure('Color', [1 1 1]);
%     
%     % Curva Teórica
%     semilogy(Eb_N0_dB, theoryBer, 'b-', 'LineWidth', 2, 'DisplayName', 'Teórico (Manchester OOK)');
%     hold on;
%     
%     % Curva Simulada
%     semilogy(Eb_N0_dB, simBerPlot, 'ro--', 'LineWidth', 1.5, 'MarkerSize', 6, 'DisplayName', 'Simulado (AWGN)');
%     
%     % Ponto Medido na Bancada (Osciloscópio)
%     if ber > 0
%         semilogy(Eb_N0_dB(end), ber, 'ks', 'MarkerSize', 8, 'MarkerFaceColor', 'g', 'DisplayName', 'Medição Bancada');
%     end
% 
%     grid on;
%     ax = gca;
%     ax.YMinorGrid = 'on';
%     ax.XMinorGrid = 'on';
%     
%     xlabel('E_b/N_0 (dB)', 'FontSize', 11, 'FontWeight', 'bold');
%     ylabel('Bit Error Rate (BER)', 'FontSize', 11, 'FontWeight', 'bold');
%     title('Curva de Desempenho: BER vs. E_b/N_0 (Manchester OOK)');
%     legend('Location', 'southwest');
%     ylim([1e-5 1]);
%     xlim([min(Eb_N0_dB) max(Eb_N0_dB)]);
%     hold off;
% 










    
%     Diagrama 1
%     nsamp = params.resampleFactor/2;   
%     hFig = eyediagram(synchSignal.getSamples(), 1* nsamp, 1, 9, 'g-');
% 
%     eyeDiagram = EyeDiagramUtils.getSegments(synchSignal.getSamples(), params.resampleFactor/2, 2);
%     
%     hLines = findobj(hFig, 'Type', 'line');
%     set(hLines, 'LineWidth', 2, 'Color', '#EDB120');
%     
%     hAxes = findobj(hFig, 'Type', 'axes'); 
%     
%     set(hFig, 'Color', [0.1216 0.1216 0.1216]); 
%     set(hAxes, 'Color', [0.1216 0.1216 0.1216]);
%     set(hAxes, 'XColor', [0.902 0.902 0.902], 'YColor', [0.902 0.902 0.902]);
%     
%     hAxes.XGrid = 'on';
%     hAxes.YGrid = 'on';
%     hAxes.GridColor = [0.15 0.15 0.15];
%     hAxes.MinorGridColor = [0.502 0.502 0.502];
%     
%     title(hAxes, 'Diagrama de Olho', 'Color', [1 1 1]);
%     xlabel(hAxes, 'Time', 'Color', [0.902 0.902 0.902]);
%     ylabel(hAxes, 'Amplitude', 'Color', [0.902 0.902 0.902]);






%     Diagrama 2
%     samplesPerSymbol = params.resampleFactor / 2;
%     numSymbolsPerSegment = 2;
% 
%     eyeSegments = EyeDiagramUtils.getSegments(synchSignal, samplesPerSymbol, numSymbolsPerSegment);
%     
%     % intervalos de símbolo T_s
%     segmentLength = size(eyeSegments, 2);
%     t = linspace(0, numSymbolsPerSegment, segmentLength);
% 
%     hFig = figure('Color', [0.0902 0.0902 0.0902]);
%     ax = axes('Parent', hFig, 'Color', [0.1216 0.1216 0.1216], 'XColor', [0.9 0.9 0.9], 'YColor', [0.9 0.9 0.9]);
%     hold(ax, 'on');
%     
%     %eyeSegments', cada linha é desenhada como uma curva sobreposta
%     plot(ax, t, eyeSegments', 'Color', '#EDB120', 'LineWidth', 0.8);
% 
%     xlabel(ax, 'Tempo (em símbolos T_s)');
%     ylabel(ax, 'Amplitude');
%     title(ax, 'Eye Diagram', 'Color', [0.9 0.9 0.9]);
%     grid(ax, 'on');
%     ax.GridColor = [0.15 0.15 0.15];
%     ax.GridAlpha = 0.8;
%     hold(ax, 'off');








%     % =============== BER vs SNR =============== 
%     EbNo_vetor = 0:1:12;
%     BER_sim = zeros(size(EbNo_vetor));
%     
%     txSamples = txSignal.getSamples();
%     samplesPerBit = params.rxSampleRate / params.bitRate;
%     
%     copiaSinalSync =  synchSignal;
%     
%     p_avg = mean(txSamples.^2);
%     
%     % loop Monte Carlo
%     for kEbNo = 1:length(EbNo_vetor)
%         EbNo_dB = 10 ^ (EbNo_vetor(kEbNo) / 10);
%         
%         sigma = sqrt((p_avg * samplesPerBit) / (2 * EbNo_dB));
%         
%         noisySamples = txSamples + sigma * randn(size(txSamples));
%         
%         copiaSinalSync.setSamples(noisySamples);
%         
%         bitsRxSim = decoder.decodeBaseBandSignal(copiaSinalSync);
%         
%         minL = min(length(bitsTx), length(bitsRxSim));
%         BER_sim(kEbNo) = sum(bitsTx(1:minL) ~= bitsRxSim(1:minL)) / minL;
%     end
%     
%     M = 2;
%     
%     BER_teorico = berawgn(EbNo_vetor, 'pam', M);
%     
%     figure;
%     semilogy(EbNo_vetor,BER_sim,'bo-','LineWidth', 2,'MarkerSize', 7);
%     hold on;
%     semilogy(EbNo_vetor,BER_teorico,'r--','LineWidth', 2);
%     grid on;
%     xlabel('E_b/N_0 [dB]');
%     ylabel('Bit Error Rate - BER');
%     title('BER: Simulação x Teoria');








