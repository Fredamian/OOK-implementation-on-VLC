clc; clear; close all;
addpath(genpath("../../main/model"));

v_AFG       = [0.5, 1.0, 1.5, 2.0, 2.5, 3.0];
Ibias_lista = [400, 300, 250, 200, 100]; % mA

% Cada linha corresponde a um I_bias de Ibias_lista

% 500 mA = 0.078, 0.157, 0.236, 0.315, 0.394, 0.473;  

OMI_matriz = [
    0.1099, 0.2194, 0.3297, 0.4396, 0.5485, 0.6594;  % 400 mA
    0.1116, 0.2231, 0.3347, 0.4462, 0.5578, 0.6693;  % 300 mA
    0.1137, 0.2273, 0.3410, 0.4547, 0.5684, 0.6820;  % 250 mA
    0.1166, 0.2332, 0.3498, 0.4664, 0.5831, 0.6997;  % 200 mA
    0.1212, 0.2424, 0.3636, 0.4848, 0.600, 0.7272;   % 100 mA
];



pastaSaida = 'resultados_aquario_c_agua_0p4m_pastilha';
if ~exist(pastaSaida, 'dir')
    mkdir(pastaSaida);
end

% Carrega as referências B2B (EO_max_ref e EO_mean_ref)
dadosRef = load('./eop_ref/referencia_bancada.mat');
if isfield(dadosRef, 'ref')
    EO_max_ref  = dadosRef.ref.EO_max_ref;
    EO_mean_ref = dadosRef.ref.EO_mean_ref;
elseif isfield(dadosRef, 'EO_max_ref')
    EO_max_ref  = dadosRef.EO_max_ref;
    EO_mean_ref = dadosRef.EO_mean_ref;
else
    error('Arquivo de referência não contém EO_max_ref / EO_mean_ref. Rode gerar_referencia_b2b_eop.m primeiro.');
end

mdo3012 = Mdo3012Analyzer("USB0::0x0699::0x0408::C024549::INSTR");

try
    mdo3012.initiateDefaultConnection();
    disp(['Status da Conexão: ', num2str(mdo3012.isConnected())]);

    params = ManchesterOokParameters();
    params.setBitRate(1000e3);

    encoder = ManchesterOokEncoder(params);
    decoder = ManchesterOokDecoder(params);

    honScale = 10000 / 10 / params.rxSampleRate;
    mdo3012.setMdoHorizontalScale(honScale);

    bitsTx    = randi([0 1], 1, params.recommendedBitNumber);
    txSignal  = encoder.generateBaseBandSignal(bitsTx);
    txSamples = txSignal.getSamples();

    mdo3012.writeSamples(txSignal);

    % Pré-alocação das matrizes [numIbias x numVpp]
    numBias = length(Ibias_lista);
    numVpp  = length(v_AFG);

    EOP_max_matriz  = nan(numBias, numVpp);
    EOP_mean_matriz = nan(numBias, numVpp);
    BER_matriz      = nan(numBias, numVpp);
    Q_matriz        = nan(numBias, numVpp);
    rxSamples_todos = cell(numBias, numVpp);

    for b = 1:numBias
        Ibias_atual = Ibias_lista(b);
        OMI_atual   = OMI_matriz(b, :);

        fprintf('\n=====================================================\n');
        input(sprintf('>>> Ajuste a fonte DC para I_bias = %d mA e pressione ENTER...', Ibias_atual), 's');
        fprintf('Iniciando calculos');

        for k = 1:numVpp
            try
                mdo3012.setAfgAmplitude(v_AFG(k));
                pause(0.5);

                rxSignal = mdo3012.readSamples(1);

                % Normaliza e reamostra igualmente ao B2B (padrão klaas_eop_copy)
                normRxSignal = SignalUtils.normalizeSignal(rxSignal);
                if (txSignal.getSampleRate() ~= normRxSignal.getSampleRate())
                    normRxSignal = SignalUtils.resampleSignalToMatchSampleRate(txSignal, normRxSignal);
                end

                synchSignal = SignalUtils.synchronizeSignals(txSignal, normRxSignal);

                rxSamples = synchSignal.getSamples();
                if length(rxSamples) > length(txSamples)
                    rxSamples = rxSamples(1:length(txSamples));
                    synchSignal.setSamples(rxSamples);
                end
                rxSamples_todos{b, k} = rxSamples;

                % Decodificação e BER
                bitsRx = decoder.decodeBaseBandSignal(synchSignal);
%                 minLen = min(length(bitsTx), length(bitsRx));
%                 numBitErrors = sum(bitsTx(1:minLen) ~= bitsRx(1:minLen));
                
                

                % Cálculo de Q e EOP (método Klaas: upsample 50x + abertura máxima Eye1)
                [Q_val, EO_max_val, EO_mean_val] = calcularMetricasOlhoKlaas(synchSignal, params.bitRate);
                Q_matriz(b, k) = Q_val;

                if EO_max_val > 0
                    EOP_max_matriz(b, k) = 10 * log10(EO_max_ref / EO_max_val);
                end
                if EO_mean_val > 0
                    EOP_mean_matriz(b, k) = 10 * log10(EO_mean_ref / EO_mean_val);
                end
                
                
                BER_Q_matriz_teste = 0.5 * erfc(Q_val / sqrt(2));
                BER_matriz(b, k) = BER_Q_matriz_teste;
                
                
                % ver BER aqui se ta com erro
                fprintf('[%d mA] Vpp = %.1f V | OMI = %.4f | BER = %.4e | Q = %.2f (%.2f dB) | EOP_max = %.2f dB | EOP_mean = %.2f dB\n', ...
                        Ibias_atual, v_AFG(k), OMI_atual(k), BER_matriz(b, k), Q_val, 20*log10(Q_val), EOP_max_matriz(b, k), EOP_mean_matriz(b, k));

                % Diagrama de Olho
                samplesPerSymbol     = round(params.resampleFactor / 2);
                numSymbolsPerSegment = 2;
                eyeSegments = EyeDiagramUtils.getSegments(synchSignal, samplesPerSymbol, numSymbolsPerSegment);

                segmentLength = size(eyeSegments, 2);
                t = linspace(0, numSymbolsPerSegment, segmentLength);

                hFig = figure('Color', [0.0902 0.0902 0.0902], 'Name', sprintf('Eye - %dmA - AFG %.1fV', Ibias_atual, v_AFG(k)));
                ax = axes('Parent', hFig, 'Color', [0.1216 0.1216 0.1216], 'XColor', [0.9 0.9 0.9], 'YColor', [0.9 0.9 0.9]);
                hold(ax, 'on');

                plotEyeDensity(ax, t, eyeSegments, 400, 300, 64);
                plot(ax, t, eyeSegments', 'Color', [0.93 0.69 0.13 0.12], 'LineWidth', 0.5);
                xlabel(ax, 'Time (Symbols)');
                ylabel(ax, 'Amplitude (a.u.)');
                title(ax, sprintf('Eye Diagram | I_{bias} = %d mA | AFG = %.1f V | OMI = %.4f | EOP = %.2f dB', ...
                      Ibias_atual, v_AFG(k), OMI_atual(k), EOP_max_matriz(b, k)), 'Color', [0.9 0.9 0.9]);
                grid(ax, 'on');
                ax.GridColor = [0.4 0.4 0.4];
                ax.GridAlpha = 0.3;
                hold(ax, 'off');
                drawnow;

                vStr = strrep(sprintf('%.1f', v_AFG(k)), '.', 'p');
                nomeBase = sprintf('eyediagram_%dmA_AFG_%sV', Ibias_atual, vStr);
                savefig(hFig, fullfile(pastaSaida, [nomeBase, '.fig']));
                saveas(hFig, fullfile(pastaSaida, [nomeBase, '.png']));
                close(hFig);

            catch errPonto
                fprintf('[%d mA] Vpp = %.1f V | OMI = %.4f | Falha na captura/sincronização (%s)\n', ...
                        Ibias_atual, v_AFG(k), OMI_atual(k), errPonto.message);
            end
        end
    end

    fprintf('\nja caba\n');

    % Gráfico EOP_max vs OMI no fim
    hEop = figure('Name', 'Curvas EOP vs OMI - Todos os Ibias');
    hold on;
    marcadores = {'-o', '-s', '-^', '-d', '-v'};
    legendas   = cell(1, numBias);

    for b = 1:numBias
        plot(OMI_matriz(b, :), EOP_max_matriz(b, :), marcadores{b}, ...
             'LineWidth', 2, 'MarkerSize', 7);
        legendas{b} = sprintf('I_{bias} = %d mA', Ibias_lista(b));
    end

    hold off;
    grid on;
    xlabel('OMI');
    ylabel('EOP (dB)');
    title('Eye Opening Penalty (EOP_{max}) vs OMI para Diferentes Correntes de Polarização');
    legend(legendas, 'Location', 'best');

    savefig(hEop, fullfile(pastaSaida, 'curva_EOP_vs_OMI_todos_Ibias.fig'));
    saveas(hEop, fullfile(pastaSaida, 'curva_EOP_vs_OMI_todos_Ibias.png'));
    
    
    % ==================== GRÁFICO SNR vs OMI ====================
    SNR_matriz = 20 * log10(Q_matriz);

    hSnr = figure('Name', 'Curvas SNR vs OMI - Todos os Ibias');
    hold on;
    for b = 1:numBias
        plot(OMI_matriz(b, :), SNR_matriz(b, :), marcadores{b}, ...
             'LineWidth', 2, 'MarkerSize', 7);
    end
    hold off;
    grid on;
    xlabel('OMI');
    ylabel('SNR (dB)');
    title('SNR vs OMI para Diferentes Correntes de Polarização');
    legend(legendas, 'Location', 'best');

    savefig(hSnr, fullfile(pastaSaida, 'curva_SNR_vs_OMI_todos_Ibias.fig'));
    saveas(hSnr, fullfile(pastaSaida, 'curva_SNR_vs_OMI_todos_Ibias.png'));

    
    % ==================== GRÁFICO BER (VIA FATOR Q) vs OMI ====================
    BER_Q_matriz = 0.5 * erfc(Q_matriz / sqrt(2));
    BER_Q_plot   = max(BER_Q_matriz, 1e-60);

    hBer = figure('Name', 'Curvas BER (via Q) vs OMI - Todos os Ibias');
    for b = 1:numBias
        semilogy(OMI_matriz(b, :), BER_Q_plot(b, :), marcadores{b}, ...
                 'LineWidth', 2, 'MarkerSize', 7);
        hold on;
    end
    yline(1e-9, '--k', 'BER = 10^{-9}', 'LabelHorizontalAlignment', 'left', 'LineWidth', 1.2);
    hold off;

    grid on;
    ylim([1e-50 1e-2]);
    yticks(10.^(-50:10:0));
    xlabel('OMI');
    ylabel('BER Estimado (via Fator Q)');
    title('BER Estimado vs OMI para Diferentes Correntes de Polarização');
    legend([legendas, {'Limiar 10^{-9}'}], 'Location', 'best');

    savefig(hBer, fullfile(pastaSaida, 'curva_BER_Q_vs_OMI_todos_Ibias.fig'));
    saveas(hBer, fullfile(pastaSaida, 'curva_BER_Q_vs_OMI_todos_Ibias.png'));
    
     
%     % ==================== ESQUECE ====================

%     BER_plot = max(BER_matriz, 1e-6);
% 
%     hBer = figure('Name', 'Curvas BER vs OMI - Todos os Ibias');
%     for b = 1:numBias
%         semilogy(OMI_matriz(b, :), BER_plot(b, :), marcadores{b}, ...
%                  'LineWidth', 2, 'MarkerSize', 7);
%         hold on;
%     end
%     hold off;
%     grid on;
%     ylim([1e-6 1]);
%     xlabel('OMI');
%     ylabel('BER');
%     title('BER vs OMI para Diferentes Correntes de Polarização');
%     legend(legendas, 'Location', 'best');
%     
%     savefig(hBer, fullfile(pastaSaida, 'curva_BER_vs_OMI_todos_Ibias.fig'));
%     saveas(hBer, fullfile(pastaSaida, 'curva_BER_vs_OMI_todos_Ibias.png'));
    

%     save(fullfile(pastaSaida, 'dados_completos_EOP_todos_Ibias.mat'), ...
%          'v_AFG', 'Ibias_lista', 'OMI_matriz', 'EOP_max_matriz', 'EOP_mean_matriz', ...
%          'BER_matriz', 'Q_matriz', 'rxSamples_todos', 'txSamples');

    save(fullfile(pastaSaida, 'dados_completos_EOP_todos_Ibias.mat'), ...
         'v_AFG', 'Ibias_lista', 'OMI_matriz', 'EOP_max_matriz', 'EOP_mean_matriz', ...
         'BER_matriz', 'BER_Q_matriz', 'Q_matriz', 'SNR_matriz', 'rxSamples_todos', 'txSamples');
 

    mdo3012.disconnect();

catch ex
    fprintf("Erro durante a execução: %s %s\n", ex.identifier, ex.message);
    for j = 1:numel(ex.stack)
        disp(ex.stack(j));
    end
    mdo3012.disconnect();
end


% Funções

function [Q, EO_max, EO_mean] = calcularMetricasOlhoKlaas(synchSignal, bitRate)
    amostras = double(synchSignal.getSamples()).';
    amostras = amostras - mean(amostras); % Garante Vth = 0
    
    % ou colocar aqui os de Manchester
    fs  = double(synchSignal.getSampleRate());
    sps = round(fs / bitRate);

    % igual a klaas_eop_copy.m (Upsamp_Factor = 50)
    
    upFactor = 50;
    oldIdx = 0 : numel(amostras) - 1;
    newIdx = 0 : (1 / upFactor) : (numel(amostras) - 1 / upFactor);
    vUp = interp1(oldIdx, amostras, newIdx, 'linear');

    N_samp_p_sim = sps * upFactor;
    numBits = floor(numel(vUp) / N_samp_p_sim);
    eyeMat = reshape(vUp(1 : numBits * N_samp_p_sim), N_samp_p_sim, numBits).';

    % Separa nível alto (>= 0) e nível baixo (< 0) em cada coluna
    matPos = eyeMat;
    matNeg = eyeMat;
    matPos(eyeMat < 0)  = NaN;
    matNeg(eyeMat >= 0) = NaN;

    % Perfil de abertura pior caso e médio
    maxPos  = min(matPos, [], 1, 'omitnan');
    maxNeg  = max(matNeg, [], 1, 'omitnan');
    maxVect = maxPos - maxNeg;

    meanPos  = mean(matPos, 1, 'omitnan');
    meanNeg  = mean(matNeg, 1, 'omitnan');
    meanVect = meanPos - meanNeg;

    % Busca o instante de abertura máxima no 1º olho Manchester (Eye1),
    % deixando margem de 5% antes da transição do meio do bit
    eyeSpace = 0.05;
    limiteEye1 = max(1, round(N_samp_p_sim / 2) - round(N_samp_p_sim * eyeSpace));
    [~, colMax] = max(maxVect(1:limiteEye1));

    EO_max  = maxVect(colMax);
    EO_mean = meanVect(colMax);

    posCol = matPos(:, colMax);
    negCol = matNeg(:, colMax);
    posCol = posCol(isfinite(posCol));
    negCol = negCol(isfinite(negCol));

    mu1    = mean(posCol);
    mu0    = mean(negCol);
    sigma1 = std(posCol, 0);
    sigma0 = std(negCol, 0);

    Q = (mu1 - mu0) / max(sigma1 + sigma0, 1e-6);
end

function plotEyeDensity(ax, t, segments, nBinsX, nBinsY, upFactor)
    if nargin < 4 || isempty(nBinsX), nBinsX = 400; end
    if nargin < 5 || isempty(nBinsY), nBinsY = 300; end

    nSeg = size(segments, 1);
    segmentLength = numel(t);

    if nSeg == 0 || isempty(segments)
        warning('A matriz de segmentos está vazia.');
        return;
    end

    minUpFactor = ceil(5 * nBinsX / max(segmentLength - 1, 1));
    if nargin < 6 || isempty(upFactor) || upFactor < minUpFactor
        upFactor = max(minUpFactor, 64);
    end

    tFine = linspace(t(1), t(end), (segmentLength - 1) * upFactor + 1);
    yFine = interp1(t(:), segments.', tFine(:), 'linear');

    yMax = 1.05 * max(abs(yFine(:)));
    if yMax == 0 || isnan(yMax), yMax = 1.0; end

    xIdxVec = round((tFine(:) - t(1)) / (t(end) - t(1)) * (nBinsX - 1)) + 1;
    xIdx = repmat(xIdxVec, 1, nSeg);
    yIdx = round((yFine + yMax) / (2 * yMax) * (nBinsY - 1)) + 1;

    xIdx = min(max(xIdx, 1), nBinsX);
    yIdx = min(max(yIdx, 1), nBinsY);

    validMask = ~isnan(xIdx(:)) & ~isnan(yIdx(:));
    H = accumarray([yIdx(validMask) xIdx(validMask)], 1, [nBinsY nBinsX]);

    sigma = 1.0;
    [gx, gy] = meshgrid(-2:2, -2:2);
    g = exp(-(gx.^2 + gy.^2) / (2 * sigma^2));
    g = g / sum(g(:));
    H = conv2(H, g, 'same');

    Hn = log10(1 + H);
    maxHn = max(Hn(:));
    if maxHn > 0
        Hn = Hn / maxHn;
    end

    xC = linspace(t(1), t(end), nBinsX);
    yC = linspace(-yMax, yMax, nBinsY);

    hImg = imagesc(ax, xC, yC, Hn);
    set(hImg, 'AlphaData', Hn > 0.01);
    axis(ax, 'xy');

    colormap(ax, jet(256));
    cb = colorbar(ax);
    cb.Label.String = 'Relative Density (log)';
    cb.Color = [0.9 0.9 0.9];

    xlim(ax, [t(1) t(end)]);
    ylim(ax, [-yMax yMax]);
end