%
% =========================================================================
% 
% curva_fit - Função fit para as curvas de resultados medidos 
% 
% by GPTUFES
% Julho 2013
% ========================================================================= 


% function [x_fit, y_fit] = curva_fit(x,y)
function y_fit = curva_fit(x,y,n)

% % Ajusta o vetor y para valores positivos entre 0 e 1
% y = -(y/100);
% 
% % Encontra o maximo e o minimo
% x_min = min(x);
% x_max = max(x);
% 
% % interpola os valores do eixo x 
% x_fit = x_min:0.025:x_max;    
% 
% % ajusta a curva
% y_fit  = berfit(x,y,x_fit); 
% 
% % Reajusta os valores de y para o intervalo inicial
% y_fit  = -(y_fit.*100);

p     = polyfit(x,y,n);
y_fit = polyval(p,x);

end

%