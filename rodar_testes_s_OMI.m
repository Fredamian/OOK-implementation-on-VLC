% ==================== Substituir OLHO tirando o OMI ====================


% clc; clear; close all;
% 
% pastaOrigem = 'resultado_EOP_OMI/novos/resultados_aquario_c_agua_0p4m_teste7';
% pastaSaida  = 'resultado_EOP_OMI/resultados_aquario_c_agua_0p4m_24_11_26_teste7';
% 
% if ~exist(pastaSaida, 'dir')
%     mkdir(pastaSaida);
% end
% 
% arquivosFig = dir(fullfile(pastaOrigem, 'eyediagram_*.fig'));
% 
% for i = 1:length(arquivosFig)
%     caminhoFig = fullfile(pastaOrigem, arquivosFig(i).name);
% 
%     hFig = openfig(caminhoFig, 'invisible');
%     ax = findobj(hFig, 'Type', 'axes');
% 
%     ax.Title.String = regexprep(ax.Title.String, '\|\s*OMI\s*=\s*[^|]*\|', '|');
% 
%     [~, nomeBase, ~] = fileparts(arquivosFig(i).name);
%     savefig(hFig, fullfile(pastaSaida, [nomeBase, '.fig']));
%     saveas(hFig, fullfile(pastaSaida, [nomeBase, '.png']));
%     close(hFig);
% end










% ==================== Substituir OLHO para ficar com EOP, SNR, BER ====================
% 
% 
% clc; clear; close all;
% addpath(genpath("../../../main/model")); % para reconhecer EyeDiagramUtils
% 
% pastaOrigem = 'resultado_EOP_OMI/novos/resultados_aquario_c_agua_0p4m_teste7';
% pastaSaida  = 'resultado_EOP_OMI/resultados_aquario_c_agua_0p4m_24_11_26_teste7_c_SNR_BER_EOP';
% 
% if ~exist(pastaSaida, 'dir')
%     mkdir(pastaSaida);
% end
% 
% % Carrega as métricas e sinais já sincronizados do .mat
% dados = load(fullfile(pastaOrigem, 'dados_completos_EOP_todos_Ibias.mat'));
% 
% params = ManchesterOokParameters();
% params.setBitRate(1000e3);
% 
% % Cria um objeto Signal válido via encoder para reaproveitar a estrutura
% encoder     = ManchesterOokEncoder(params);
% synchSignal = encoder.generateBaseBandSignal([0 1]);
% 
% samplesPerSymbol     = round(params.resampleFactor / 2);
% numSymbolsPerSegment = 2;
% 
% for b = 1:length(dados.Ibias_lista)
%     Ibias_atual = dados.Ibias_lista(b);
% 
%     for k = 1:length(dados.v_AFG)
%         rxSamples = dados.rxSamples_todos{b, k};
%         if isempty(rxSamples)
%             fprintf('[%d mA] Vpp = %.1f V | Sem amostras salvas, pulando.\n', Ibias_atual, dados.v_AFG(k));
%             continue;
%         end
% 
%         v_atual = dados.v_AFG(k);
%         eop_val = dados.EOP_max_matriz(b, k);
%         snr_val = dados.SNR_matriz(b, k);
%         ber_val = dados.BER_Q_matriz(b, k);
% 
%         % Atualiza apenas as amostras no objeto Signal já existente
%         synchSignal.setSamples(rxSamples);
% 
%         eyeSegments = EyeDiagramUtils.getSegments(synchSignal, samplesPerSymbol, numSymbolsPerSegment);
%         segmentLength = size(eyeSegments, 2);
%         t = linspace(0, numSymbolsPerSegment, segmentLength);
% 
%         hFig = figure('Color', [0.0902 0.0902 0.0902], ...
%                       'Name', sprintf('Eye - %dmA - AFG %.1fV', Ibias_atual, v_atual));
%         ax = axes('Parent', hFig, 'Color', [0.1216 0.1216 0.1216], ...
%                   'XColor', [0.9 0.9 0.9], 'YColor', [0.9 0.9 0.9]);
%         hold(ax, 'on');
% 
%         plotEyeDensity(ax, t, eyeSegments, 400, 300, 64);
%         plot(ax, t, eyeSegments', 'Color', [0.93 0.69 0.13 0.12], 'LineWidth', 0.5);
% 
%         xlabel(ax, 'Time (Symbols)');
%         ylabel(ax, 'Amplitude (a.u.)');
% 
%         % Título em 2 linhas (sem OMI, com EOP, SNR e BER) para não cortar nas bordas
%         titulo2Linhas = {sprintf('Eye Diagram | I_{bias} = %d mA | AFG = %.1f V', Ibias_atual, v_atual), ...
%                          sprintf('EOP = %.2f dB | SNR = %.2f dB | BER = %.2e', eop_val, snr_val, ber_val)};
%         title(ax, titulo2Linhas, 'Color', [0.9 0.9 0.9]);
% 
%         grid(ax, 'on');
%         ax.GridColor = [0.4 0.4 0.4];
%         ax.GridAlpha = 0.3;
%         hold(ax, 'off');
%         drawnow;
% 
%         vStr = strrep(sprintf('%.1f', v_atual), '.', 'p');
%         nomeBase = sprintf('eyediagram_%dmA_AFG_%sV', Ibias_atual, vStr);
% 
%         savefig(hFig, fullfile(pastaSaida, [nomeBase, '.fig']));
%         saveas(hFig, fullfile(pastaSaida, [nomeBase, '.png']));
%         close(hFig);
%     end
% end
% 
% fprintf('Concluído! Todos os arquivos .fig e .png foram salvos em: %s\n', pastaSaida);
% 
% 
% % ==================== FUNÇÃO AUXILIAR ====================
% function plotEyeDensity(ax, t, segments, nBinsX, nBinsY, upFactor)
%     if nargin < 4 || isempty(nBinsX), nBinsX = 400; end
%     if nargin < 5 || isempty(nBinsY), nBinsY = 300; end
% 
%     nSeg = size(segments, 1);
%     segmentLength = numel(t);
% 
%     if nSeg == 0 || isempty(segments)
%         warning('A matriz de segmentos está vazia.');
%         return;
%     end
% 
%     minUpFactor = ceil(5 * nBinsX / max(segmentLength - 1, 1));
%     if nargin < 6 || isempty(upFactor) || upFactor < minUpFactor
%         upFactor = max(minUpFactor, 64);
%     end
% 
%     tFine = linspace(t(1), t(end), (segmentLength - 1) * upFactor + 1);
%     yFine = interp1(t(:), segments.', tFine(:), 'linear');
% 
%     yMax = 1.05 * max(abs(yFine(:)));
%     if yMax == 0 || isnan(yMax), yMax = 1.0; end
% 
%     xIdxVec = round((tFine(:) - t(1)) / (t(end) - t(1)) * (nBinsX - 1)) + 1;
%     xIdx = repmat(xIdxVec, 1, nSeg);
%     yIdx = round((yFine + yMax) / (2 * yMax) * (nBinsY - 1)) + 1;
% 
%     xIdx = min(max(xIdx, 1), nBinsX);
%     yIdx = min(max(yIdx, 1), nBinsY);
% 
%     validMask = ~isnan(xIdx(:)) & ~isnan(yIdx(:));
%     H = accumarray([yIdx(validMask) xIdx(validMask)], 1, [nBinsY nBinsX]);
% 
%     sigma = 1.0;
%     [gx, gy] = meshgrid(-2:2, -2:2);
%     g = exp(-(gx.^2 + gy.^2) / (2 * sigma^2));
%     g = g / sum(g(:));
%     H = conv2(H, g, 'same');
% 
%     Hn = log10(1 + H);
%     maxHn = max(Hn(:));
%     if maxHn > 0
%         Hn = Hn / maxHn;
%     end
% 
%     xC = linspace(t(1), t(end), nBinsX);
%     yC = linspace(-yMax, yMax, nBinsY);
% 
%     hImg = imagesc(ax, xC, yC, Hn);
%     set(hImg, 'AlphaData', Hn > 0.01);
%     axis(ax, 'xy');
% 
%     colormap(ax, jet(256));
%     cb = colorbar(ax);
%     cb.Label.String = 'Relative Density (log)';
%     cb.Color = [0.9 0.9 0.9];
% 
%     xlim(ax, [t(1) t(end)]);
%     ylim(ax, [-yMax yMax]);
% end










% ==================== Substituir OLHO para ficar com EOP, SNR, BER ====================
% 
% clc; clear; close all;
% addpath(genpath("../../main/model"));
% 
% pastaOrigem = 'resultado_EOP_OMI/novos/resultados_aquario_c_agua_0p4m_teste7';
% pastaSaida  = 'resultado_EOP_OMI/resultados_aquario_c_agua_0p4m_24_11_26_teste7_apenas_SNR';
% 
% if ~exist(pastaSaida, 'dir')
%     mkdir(pastaSaida);
% end
% 
% % Carrega as métricas e sinais já sincronizados do .mat
% dados = load(fullfile(pastaOrigem, 'dados_completos_EOP_todos_Ibias.mat'));
% 
% params = ManchesterOokParameters();
% params.setBitRate(1000e3);
% 
% % Cria um objeto Signal válido via encoder para reaproveitar a estrutura
% encoder     = ManchesterOokEncoder(params);
% synchSignal = encoder.generateBaseBandSignal([0 1]);
% 
% samplesPerSymbol     = round(params.resampleFactor / 2);
% numSymbolsPerSegment = 2;
% 
% for b = 1:length(dados.Ibias_lista)
%     Ibias_atual = dados.Ibias_lista(b);
% 
%     for k = 1:length(dados.v_AFG)
%         rxSamples = dados.rxSamples_todos{b, k};
%         if isempty(rxSamples)
%             fprintf('[%d mA] Vpp = %.1f V | Sem amostras salvas, pulando.\n', Ibias_atual, dados.v_AFG(k));
%             continue;
%         end
% 
%         v_atual = dados.v_AFG(k);
%         snr_val = dados.SNR_matriz(b, k);
% 
%         % Atualiza apenas as amostras no objeto Signal já existente
%         synchSignal.setSamples(rxSamples);
% 
%         eyeSegments = EyeDiagramUtils.getSegments(synchSignal, samplesPerSymbol, numSymbolsPerSegment);
%         segmentLength = size(eyeSegments, 2);
%         t = linspace(0, numSymbolsPerSegment, segmentLength);
% 
%         hFig = figure('Color', [0.0902 0.0902 0.0902], ...
%                       'Name', sprintf('Eye - %dmA - AFG %.1fV', Ibias_atual, v_atual));
%         ax = axes('Parent', hFig, 'Color', [0.1216 0.1216 0.1216], ...
%                   'XColor', [0.9 0.9 0.9], 'YColor', [0.9 0.9 0.9]);
%         hold(ax, 'on');
% 
%         plotEyeDensity(ax, t, eyeSegments, 400, 300, 64);
%         plot(ax, t, eyeSegments', 'Color', [0.93 0.69 0.13 0.12], 'LineWidth', 0.5);
% 
%         xlabel(ax, 'Time (Symbols)');
%         ylabel(ax, 'Amplitude (a.u.)');
% 
%         % Título apenas com I_bias, AFG e SNR (cabe em 1 linha sem cortar)
%         title(ax, sprintf('Eye Diagram | I_{bias} = %d mA | AFG = %.1f V | SNR = %.2f dB', ...
%               Ibias_atual, v_atual, snr_val), 'Color', [0.9 0.9 0.9]);
% 
%         grid(ax, 'on');
%         ax.GridColor = [0.4 0.4 0.4];
%         ax.GridAlpha = 0.3;
%         hold(ax, 'off');
%         drawnow;
% 
%         vStr = strrep(sprintf('%.1f', v_atual), '.', 'p');
%         nomeBase = sprintf('eyediagram_%dmA_AFG_%sV', Ibias_atual, vStr);
% 
%         savefig(hFig, fullfile(pastaSaida, [nomeBase, '.fig']));
%         saveas(hFig, fullfile(pastaSaida, [nomeBase, '.png']));
%         close(hFig);
%     end
% end
% 
% fprintf('Concluído! Todos os arquivos .fig e .png foram salvos em: %s\n', pastaSaida);
% 
% 
% % ==================== FUNÇÃO AUXILIAR ====================
% function plotEyeDensity(ax, t, segments, nBinsX, nBinsY, upFactor)
%     if nargin < 4 || isempty(nBinsX), nBinsX = 400; end
%     if nargin < 5 || isempty(nBinsY), nBinsY = 300; end
% 
%     nSeg = size(segments, 1);
%     segmentLength = numel(t);
% 
%     if nSeg == 0 || isempty(segments)
%         warning('A matriz de segmentos está vazia.');
%         return;
%     end
% 
%     minUpFactor = ceil(5 * nBinsX / max(segmentLength - 1, 1));
%     if nargin < 6 || isempty(upFactor) || upFactor < minUpFactor
%         upFactor = max(minUpFactor, 64);
%     end
% 
%     tFine = linspace(t(1), t(end), (segmentLength - 1) * upFactor + 1);
%     yFine = interp1(t(:), segments.', tFine(:), 'linear');
% 
%     yMax = 1.05 * max(abs(yFine(:)));
%     if yMax == 0 || isnan(yMax), yMax = 1.0; end
% 
%     xIdxVec = round((tFine(:) - t(1)) / (t(end) - t(1)) * (nBinsX - 1)) + 1;
%     xIdx = repmat(xIdxVec, 1, nSeg);
%     yIdx = round((yFine + yMax) / (2 * yMax) * (nBinsY - 1)) + 1;
% 
%     xIdx = min(max(xIdx, 1), nBinsX);
%     yIdx = min(max(yIdx, 1), nBinsY);
% 
%     validMask = ~isnan(xIdx(:)) & ~isnan(yIdx(:));
%     H = accumarray([yIdx(validMask) xIdx(validMask)], 1, [nBinsY nBinsX]);
% 
%     sigma = 1.0;
%     [gx, gy] = meshgrid(-2:2, -2:2);
%     g = exp(-(gx.^2 + gy.^2) / (2 * sigma^2));
%     g = g / sum(g(:));
%     H = conv2(H, g, 'same');
% 
%     Hn = log10(1 + H);
%     maxHn = max(Hn(:));
%     if maxHn > 0
%         Hn = Hn / maxHn;
%     end
% 
%     xC = linspace(t(1), t(end), nBinsX);
%     yC = linspace(-yMax, yMax, nBinsY);
% 
%     hImg = imagesc(ax, xC, yC, Hn);
%     set(hImg, 'AlphaData', Hn > 0.01);
%     axis(ax, 'xy');
% 
%     colormap(ax, jet(256));
%     cb = colorbar(ax);
%     cb.Label.String = 'Relative Density (log)';
%     cb.Color = [0.9 0.9 0.9];
% 
%     xlim(ax, [t(1) t(end)]);
%     ylim(ax, [-yMax yMax]);
% end







% =======================  Print do objeto    ============================
% clc; clear;
% pastaOrigem = 'resultado_EOP_OMI/novos/resultados_aquario_c_agua_0p4m_teste7';
% dados = load(fullfile(pastaOrigem, 'dados_completos_EOP_todos_Ibias.mat'));
% 
% for b = 1:length(dados.Ibias_lista)
%     Ibias_atual = dados.Ibias_lista(b);
%     fprintf('\n==================== I_bias = %d mA ====================\n', Ibias_atual);
%     fprintf('%-10s | %-14s | %-12s | %-12s | %-12s\n', 'AFG (V)', 'EOP_max (dB)', 'SNR (dB)', 'BER', 'Factor Q');
%     fprintf('----------------------------------------------------------\n');
%     
%     for k = 1:length(dados.v_AFG)
%         v_atual = dados.v_AFG(k);
%         eop_val = dados.EOP_max_matriz(b, k);
%         snr_val = dados.SNR_matriz(b, k);
%         ber_val = dados.BER_Q_matriz(b, k);
%         q_val   = dados.Q_matriz(b, k);
%         
%         fprintf('%-10.1f | %-14.2f | %-12.2f | %-12.4e | %-12.4e\n', ...
%                 v_atual, eop_val, snr_val, ber_val, q_val);
%     end
% end




% ==================== Substituir OLHO para ficar com EOP, SNR, BER, OMI, Q factor ====================

% clc; clear; close all;
% addpath(genpath("../../main/model"));
% 
% pastaOrigem = 'resultado_EOP_OMI/novos/resultados_aquario_c_agua_0p4m_teste7';
% pastaSaida  = 'resultado_EOP_OMI/resultados_aquario_c_agua_0p4m_24_11_26_teste7_SNR_EOP_BER_OMI_Q';
% 
% if ~exist(pastaSaida, 'dir')
%     mkdir(pastaSaida);
% end
% 
% % Nova matriz de OMI (linhas: 400, 300, 250, 200, 100 mA | colunas: 0.5 a 3.0 V)
% OMI_matriz_nova = [
%     0.1099, 0.2194, 0.3297, 0.4396, 0.5485, 0.6594;  % 400 mA
%     0.1116, 0.2231, 0.3347, 0.4462, 0.5578, 0.6693;  % 300 mA
%     0.1137, 0.2273, 0.3410, 0.4547, 0.5684, 0.6820;  % 250 mA
%     0.1166, 0.2332, 0.3498, 0.4664, 0.5831, 0.6997;  % 200 mA
%     0.1212, 0.2424, 0.3636, 0.4848, 0.600,  0.7272;  % 100 mA
% ];
% 
% % Carrega as métricas e sinais já sincronizados do .mat
% dados = load(fullfile(pastaOrigem, 'dados_completos_EOP_todos_Ibias.mat'));
% 
% % Atualiza a OMI_matriz na estrutura caso queira salvar um novo .mat depois
% dados.OMI_matriz = OMI_matriz_nova;
% save(fullfile(pastaSaida, 'dados_completos_EOP_todos_Ibias_novo_OMI.mat'), '-struct', 'dados');
% 
% params = ManchesterOokParameters();
% params.setBitRate(1000e3);
% 
% % Cria um objeto Signal válido via encoder para reaproveitar a estrutura
% encoder     = ManchesterOokEncoder(params);
% synchSignal = encoder.generateBaseBandSignal([0 1]);
% 
% samplesPerSymbol     = round(params.resampleFactor / 2);
% numSymbolsPerSegment = 2;
% 
% for b = 1:length(dados.Ibias_lista)
%     Ibias_atual = dados.Ibias_lista(b);
% 
%     for k = 1:length(dados.v_AFG)
%         rxSamples = dados.rxSamples_todos{b, k};
%         if isempty(rxSamples)
%             fprintf('[%d mA] Vpp = %.1f V | Sem amostras salvas, pulando.\n', Ibias_atual, dados.v_AFG(k));
%             continue;
%         end
% 
%         v_atual   = dados.v_AFG(k);
%         omi_atual = OMI_matriz_nova(b, k);
%         eop_val   = dados.EOP_max_matriz(b, k);
%         snr_val   = dados.SNR_matriz(b, k);
%         ber_val   = dados.BER_Q_matriz(b, k);
%         q_val     = dados.Q_matriz(b, k);
% 
%         % Atualiza apenas as amostras no objeto Signal já existente
%         synchSignal.setSamples(rxSamples);
% 
%         eyeSegments = EyeDiagramUtils.getSegments(synchSignal, samplesPerSymbol, numSymbolsPerSegment);
%         segmentLength = size(eyeSegments, 2);
%         t = linspace(0, numSymbolsPerSegment, segmentLength);
% 
%         hFig = figure('Color', [0.0902 0.0902 0.0902], ...
%                       'Name', sprintf('Eye - %dmA - AFG %.1fV', Ibias_atual, v_atual));
%         ax = axes('Parent', hFig, 'Color', [0.1216 0.1216 0.1216], ...
%                   'XColor', [0.9 0.9 0.9], 'YColor', [0.9 0.9 0.9]);
%         hold(ax, 'on');
% 
%         plotEyeDensity(ax, t, eyeSegments, 400, 300, 64);
%         plot(ax, t, eyeSegments', 'Color', [0.93 0.69 0.13 0.12], 'LineWidth', 0.5);
% 
%         xlabel(ax, 'Time (Symbols)');
%         ylabel(ax, 'Amplitude (a.u.)');
% 
%         % Título em 2 linhas com o novo OMI + EOP, SNR e BER
%         titulo2Linhas = {sprintf('Eye Diagram | I_{bias} = %d mA | AFG = %.1f V | OMI = %.4f', Ibias_atual, v_atual, omi_atual), ...
%                          sprintf('EOP = %.2f dB | SNR = %.2f dB | BER = %.2e | Q factor = %.2e', eop_val, snr_val, ber_val, q_val)};
%         title(ax, titulo2Linhas, 'Color', [0.9 0.9 0.9]);
% 
%         grid(ax, 'on');
%         ax.GridColor = [0.4 0.4 0.4];
%         ax.GridAlpha = 0.3;
%         hold(ax, 'off');
%         drawnow;
% 
%         vStr = strrep(sprintf('%.1f', v_atual), '.', 'p');
%         nomeBase = sprintf('eyediagram_%dmA_AFG_%sV', Ibias_atual, vStr);
% 
%         savefig(hFig, fullfile(pastaSaida, [nomeBase, '.fig']));
%         saveas(hFig, fullfile(pastaSaida, [nomeBase, '.png']));
%         close(hFig);
%     end
% end
% 
% fprintf('Concluído! Todos os arquivos .fig, .png e o .mat atualizado foram salvos em: %s\n', pastaSaida);
% 
% 
% % ==================== FUNÇÃO AUXILIAR ====================
% function plotEyeDensity(ax, t, segments, nBinsX, nBinsY, upFactor)
%     if nargin < 4 || isempty(nBinsX), nBinsX = 400; end
%     if nargin < 5 || isempty(nBinsY), nBinsY = 300; end
% 
%     nSeg = size(segments, 1);
%     segmentLength = numel(t);
% 
%     if nSeg == 0 || isempty(segments)
%         warning('A matriz de segmentos está vazia.');
%         return;
%     end
% 
%     minUpFactor = ceil(5 * nBinsX / max(segmentLength - 1, 1));
%     if nargin < 6 || isempty(upFactor) || upFactor < minUpFactor
%         upFactor = max(minUpFactor, 64);
%     end
% 
%     tFine = linspace(t(1), t(end), (segmentLength - 1) * upFactor + 1);
%     yFine = interp1(t(:), segments.', tFine(:), 'linear');
% 
%     yMax = 1.05 * max(abs(yFine(:)));
%     if yMax == 0 || isnan(yMax), yMax = 1.0; end
% 
%     xIdxVec = round((tFine(:) - t(1)) / (t(end) - t(1)) * (nBinsX - 1)) + 1;
%     xIdx = repmat(xIdxVec, 1, nSeg);
%     yIdx = round((yFine + yMax) / (2 * yMax) * (nBinsY - 1)) + 1;
% 
%     xIdx = min(max(xIdx, 1), nBinsX);
%     yIdx = min(max(yIdx, 1), nBinsY);
% 
%     validMask = ~isnan(xIdx(:)) & ~isnan(yIdx(:));
%     H = accumarray([yIdx(validMask) xIdx(validMask)], 1, [nBinsY nBinsX]);
% 
%     sigma = 1.0;
%     [gx, gy] = meshgrid(-2:2, -2:2);
%     g = exp(-(gx.^2 + gy.^2) / (2 * sigma^2));
%     g = g / sum(g(:));
%     H = conv2(H, g, 'same');
% 
%     Hn = log10(1 + H);
%     maxHn = max(Hn(:));
%     if maxHn > 0
%         Hn = Hn / maxHn;
%     end
% 
%     xC = linspace(t(1), t(end), nBinsX);
%     yC = linspace(-yMax, yMax, nBinsY);
% 
%     hImg = imagesc(ax, xC, yC, Hn);
%     set(hImg, 'AlphaData', Hn > 0.01);
%     axis(ax, 'xy');
% 
%     colormap(ax, jet(256));
%     cb = colorbar(ax);
%     cb.Label.String = 'Relative Density (log)';
%     cb.Color = [0.9 0.9 0.9];
% 
%     xlim(ax, [t(1) t(end)]);
%     ylim(ax, [-yMax yMax]);
% end




% so SNR e EOP
% 100 250 400

% ==================== Gerar Graficos ====================
clc; clear; close all;

pastaOrigem = 'resultado_EOP_OMI/novos/resultados_aquario_c_agua_0p4m_teste7';
pastaSaida  = 'resultado_EOP_OMI/resultados_aquario_c_agua_0p4m_24_11_26_teste7_Diagramas_EOP_SNR_BER_OMI_tentativa_2';

if ~exist(pastaSaida, 'dir')
    mkdir(pastaSaida);
end

OMI_matriz = [
    0.1099, 0.2194, 0.3297, 0.4396, 0.5485, 0.6594;  % 400 mA
    0.1137, 0.2273, 0.3410, 0.4547, 0.5684, 0.6820;  % 250 mA
    0.1212, 0.2424, 0.3636, 0.4848, 0.600,  0.7272;  % 100 mA
];

dados = load(fullfile(pastaOrigem, 'dados_completos_EOP_todos_Ibias.mat'));

Ibias_desejados = [400, 250, 100];
idx = ismember(dados.Ibias_lista, Ibias_desejados);

Ibias_lista    = dados.Ibias_lista(idx);
EOP_max_matriz = dados.EOP_max_matriz(idx, :);
Q_matriz       = dados.Q_matriz(idx, :);
SNR_matriz     = dados.SNR_matriz(idx, :);
BER_Q_matriz   = dados.BER_Q_matriz(idx, :);

numBias         = length(Ibias_lista);
marcadores      = {'o', 's', '^', 'd', 'v'};
cores           = lines(numBias);
numPontos       = 200;
fatorSuavizacao = 0.2; 

legendas = cell(1, numBias);
for b = 1:numBias
    legendas{b} = sprintf('I_{bias} = %d mA', Ibias_lista(b));
end

% ==================== 1. GRÁFICO EOP_max vs OMI ====================
hEop = figure('Name', 'Curvas EOP vs OMI - Todos os Ibias');
hold on;
for b = 1:numBias
    x = OMI_matriz(b, :);
    y = EOP_max_matriz(b, :);
    
    x_fino   = linspace(min(x), max(x), numPontos);
    y_linear = interp1(x, y, x_fino, 'linear');
    y_suave  = interp1(x, y, x_fino, 'pchip');
    y_fino   = (1 - fatorSuavizacao) * y_linear + fatorSuavizacao * y_suave;
    
    plot(x, y, marcadores{b}, 'Color', cores(b, :), ...
         'MarkerSize', 7, 'LineWidth', 1.5, 'HandleVisibility', 'off');
     
    % Curva suaviz
    plot(x_fino, y_fino, '-', 'Color', cores(b, :), 'LineWidth', 2, ...
         'Marker', marcadores{b}, 'MarkerIndices', 1, 'MarkerSize', 7);
end
hold off;
grid on;
xlabel('OMI');
ylabel('EOP (dB)');
title('Eye Opening Penalty (EOP_{max}) vs OMI');
legend(legendas, 'Location', 'best');

savefig(hEop, fullfile(pastaSaida, 'curva_EOP_vs_OMI_todos_Ibias.fig'));
saveas(hEop, fullfile(pastaSaida, 'curva_EOP_vs_OMI_todos_Ibias.png'));

% ==================== 2. GRÁFICO SNR vs OMI ====================
hSnr = figure('Name', 'Curvas SNR vs OMI - Todos os Ibias');
hold on;
for b = 1:numBias
    x = OMI_matriz(b, :);
    y = SNR_matriz(b, :);
    
    x_fino   = linspace(min(x), max(x), numPontos);
    y_linear = interp1(x, y, x_fino, 'linear');
    y_suave  = interp1(x, y, x_fino, 'pchip');
    y_fino   = (1 - fatorSuavizacao) * y_linear + fatorSuavizacao * y_suave;
    
    plot(x, y, marcadores{b}, 'Color', cores(b, :), ...
         'MarkerSize', 7, 'LineWidth', 1.5, 'HandleVisibility', 'off');
    plot(x_fino, y_fino, '-', 'Color', cores(b, :), 'LineWidth', 2, ...
         'Marker', marcadores{b}, 'MarkerIndices', 1, 'MarkerSize', 7);
end
hold off;
grid on;
xlabel('OMI');
ylabel('SNR (dB)');
title('SNR vs OMI');
legend(legendas, 'Location', 'best');

savefig(hSnr, fullfile(pastaSaida, 'curva_SNR_vs_OMI_todos_Ibias.fig'));
saveas(hSnr, fullfile(pastaSaida, 'curva_SNR_vs_OMI_todos_Ibias.png'));

dados.Ibias_lista    = Ibias_lista;
dados.EOP_max_matriz = EOP_max_matriz;
dados.Q_matriz       = Q_matriz;
dados.SNR_matriz     = SNR_matriz;
dados.BER_Q_matriz   = BER_Q_matriz;
dados.OMI_matriz     = OMI_matriz;

save(fullfile(pastaSaida, 'dados_completos_EOP_todos_Ibias.mat'), '-struct', 'dados');

fprintf('Os gráficos (.fig e .png) e o .mat atualizado foram salvos em: %s\n', pastaSaida);










clc; clear; close all;
addpath(genpath("../../main/model"));

pastaOrigem = 'resultado_EOP_OMI/novos/resultados_aquario_c_agua_0p4m_teste7';
pastaSaida  = 'teste';

if ~exist(pastaSaida, 'dir')
    mkdir(pastaSaida);
end

% Nova matriz de OMI (linhas: 400, 300, 250, 200, 100 mA | colunas: 0.5 a 3.0 V)
OMI_matriz_nova = [
    0.1099, 0.2194, 0.3297, 0.4396, 0.5485, 0.6594;  % 400 mA
    0.1116, 0.2231, 0.3347, 0.4462, 0.5578, 0.6693;  % 300 mA
    0.1137, 0.2273, 0.3410, 0.4547, 0.5684, 0.6820;  % 250 mA
    0.1166, 0.2332, 0.3498, 0.4664, 0.5831, 0.6997;  % 200 mA
    0.1212, 0.2424, 0.3636, 0.4848, 0.6000, 0.7272;  % 100 mA
];

% Carrega as métricas e sinais já sincronizados do .mat
dados = load(fullfile(pastaOrigem, 'dados_completos_EOP_todos_Ibias.mat'));

% Filtra apenas I_bias = 100 mA
Ibias_alvo = 100;
idxBias = find(dados.Ibias_lista == Ibias_alvo, 1);

if isempty(idxBias)
    error('I_bias = %d mA não encontrado em dados.Ibias_lista.', Ibias_alvo);
end

% Configura o objeto Signal para extrair os segmentos do olho
params = ManchesterOokParameters();
params.setBitRate(1000e3);

encoder     = ManchesterOokEncoder(params);
synchSignal = encoder.generateBaseBandSignal([0 1]);

samplesPerSymbol     = round(params.resampleFactor / 2);
numSymbolsPerSegment = 2;

numV = length(dados.v_AFG);

% Cria figura em formato vertical mais estreito com fundo branco
hFig = figure('Color', 'w', ...
              'Name', sprintf('Eye Diagrams Vertical - %d mA', Ibias_alvo), ...
              'Units', 'pixels', ...
              'Position', [100, 50, 420, 180 * numV]);

tl = tiledlayout(hFig, numV, 1, 'TileSpacing', 'compact', 'Padding', 'compact');

for k = 1:numV
    rxSamples = dados.rxSamples_todos{idxBias, k};
    omi_atual = OMI_matriz_nova(idxBias, k);

    ax = nexttile(tl);
    set(ax, 'Color', 'w', ...
            'XColor', 'k', ...
            'YColor', 'k', ...
            'Box', 'on');
    hold(ax, 'on');

    if isempty(rxSamples)
        title(ax, sprintf('I_{bias} = %d mA | OMI = %.4f (Sem amostras)', Ibias_alvo, omi_atual), ...
              'Color', 'k');
        grid(ax, 'on');
        ax.GridColor = [0 0 0];
        ax.GridAlpha = 0.2;
        pbaspect(ax, [1.6 1 1]);
        hold(ax, 'off');
        continue;
    end

    % Reconstrói o olho
    synchSignal.setSamples(rxSamples);
    eyeSegments   = EyeDiagramUtils.getSegments(synchSignal, samplesPerSymbol, numSymbolsPerSegment);
    segmentLength = size(eyeSegments, 2);
    t = linspace(0, numSymbolsPerSegment, segmentLength);

    % Plota densidade (sem colorbar) e traços
    plotEyeDensity(ax, t, eyeSegments, 400, 300, 64);
    plot(ax, t, eyeSegments', 'Color', [0.93 0.69 0.13 0.12], 'LineWidth', 0.5);

    % Apenas a barra/eixo de amplitude (rótulo Y) em preto
    ylabel(ax, 'Amplitude', 'Color', 'k');

    % Mantém o eixo X (Time) apenas no último gráfico de baixo em preto
    if k == numV
        xlabel(ax, 'Time (Symbols)', 'Color', 'k');
    else
        xticklabels(ax, []);
    end

    % Título exibindo apenas o valor de OMI em preto
    title(ax, sprintf('OMI = %.4f', omi_atual), 'Color', 'k');

    % Grid ligado em preto (com leve transparência para não poluir o olho)
    grid(ax, 'on');
    ax.GridColor = [0 0 0];
    ax.GridAlpha = 0.2;

    % Proporção visual equilibrada para cada diagrama de olho
    pbaspect(ax, [1.6 1 1]);

    hold(ax, 'off');
end

% title(tl, sprintf('Eye Diagrams | I_{bias} = %d mA', Ibias_alvo), ...
%       'Color', 'k', 'FontWeight', 'bold');

drawnow;

nomeBase = sprintf('eyediagram_vertical_%dmA_OMI', Ibias_alvo);
savefig(hFig, fullfile(pastaSaida, [nomeBase, '.fig']));
exportgraphics(hFig, fullfile(pastaSaida, [nomeBase, '.png']), ...
               'Resolution', 300, 'BackgroundColor', 'w');

fprintf('Concluído! Plot vertical salvo em: %s\n', fullfile(pastaSaida, [nomeBase, '.png']));


% ==================== FUNÇÃO AUXILIAR ====================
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

    xlim(ax, [t(1) t(end)]);
    ylim(ax, [-yMax yMax]);
end
