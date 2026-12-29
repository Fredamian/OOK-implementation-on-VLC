load('../eop_ref/referencia_bancada.mat'); 

dados1 = load('resultados_aquario_agua_0p4m_todos/dados_completos_EOP_todos_Ibias.mat');
dados2 = load('resultados_aquario_agua_0p4m_todos_teste2/dados_completos_EOP_todos_Ibias.mat');
dados3 = load('resultados_aquario_agua_0p4m_todos_teste3/dados_completos_EOP_todos_Ibias.mat');


eop1 = dados1.EOP_matriz;
eop2 = dados2.EOP_matriz;
eop3 = dados3.EOP_matriz;


Ibias_lista = dados1.Ibias_lista;
v_AFG       = dados1.v_AFG;
OMI_matriz  = dados1.OMI_matriz;


eop_stack  = cat(3, eop1, eop2, eop3);
EOP_media  = mean(eop_stack, 3, 'omitnan');
EOP_desvio = std(eop_stack, 0, 3, 'omitnan');


for b = 1:length(Ibias_lista)
    fprintf('\n>>> I_bias = %d mA:\n', Ibias_lista(b));

    for k = 1:length(v_AFG)
        fprintf('    %4.1f    | %.4f  |    %6.2f    |    %6.2f    |    %6.2f    |  %6.2f ± %.2f\n', ...
            v_AFG(k), OMI_matriz(b, k), eop1(b, k), eop2(b, k), eop3(b, k), ...
            EOP_media(b, k), EOP_desvio(b, k));
    end
end
% 
% fprintf('MATRIZ EOP MÉDIA COMPLETA [5 x 6]:\n');
% disp(EOP_media);




% figure('Name', 'Curva Média EOP vs OMI - 3 Testes');
% hold on;
% marcadores = {'-o', '-s', '-^', '-d', '-v'};
% legendas   = cell(1, length(Ibias_lista));
% 
% for b = 1:length(Ibias_lista)
%     errorbar(OMI_matriz(b, :), EOP_media(b, :), EOP_desvio(b, :), marcadores{b}, ...
%         'LineWidth', 2, 'MarkerSize', 7, 'CapSize', 6);
%     legendas{b} = sprintf('I_{bias} = %d mA', Ibias_lista(b));
% end
% 
% hold off;
% grid on;
% xlabel('OMI');
% ylabel('EOP Médio (dB)');
% title('Eye Opening Penalty (EOP) Médio vs OMI (3 Repetições)');
% legend(legendas, 'Location', 'best');


% rx_sinal = responses(1, 1).rxSignal;



% amostras = rx_sinal.getSamples(); 
% 
% amostras_por_simbolo = 10; 
% eyediagram(amostras, round(amostras_por_simbolo * 2));

% savefig('eyediagram_800mA_AFG_3_3m.fig');

% title('Diagrama de Olho');
% xlabel('Amostras');
% ylabel('Amplitude');
% grid on;