% so SNR e EOP
% 100 250 400

% ==================== Gerar Graficos ====================

clc; clear; close all;

pastaOrigem = './';
pastaSaida  = 'resultado_diagramas/';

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

fprintf('done');

