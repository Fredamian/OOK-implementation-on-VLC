% 
% =========================================================================
% Resultados Experimentais da Transmissão NRZ-unipolar Manchester
% 
% ========================================================================= 

% Inicialização
clc, clear, close all;

% Variação de OMI
OMI_400mA = [0.109900000000000,0.219400000000000,0.329700000000000,0.439600000000000,0.548500000000000,0.659400000000000];
OMI_250mA = [0.113700000000000,0.227300000000000,0.341000000000000,0.454700000000000,0.568400000000000,0.682000000000000];
OMI_100mA = [0.121200000000000,0.242400000000000,0.363600000000000,0.484800000000000,0.600000000000000,0.727200000000000];

% Resultado EoP
EOP_400mA =  [2.42987849716327,1.05337626480775,1.68198275773244,2.14734770097761,3.22100708316853,4.42076025393603];
EOP_250mA = [2.49402715788973,1.05337626480740,1.24899393779082,1.15491925257233,1.03257468840222,1.12400848280083];
EOP_100mA = [1.63279135681071,0.773557750927747,0.809762097468134,0.797763729907273,0.602228366150309,0.602228366150198];

% Curvas de Tendencia dos Resultados 
EOP_400mA_fit   = curva_fit(OMI_400mA,EOP_400mA,3);    % 400mA
EOP_250mA_fit   = curva_fit(OMI_250mA,EOP_250mA,2);    % 250mA
EOP_100mA_fit   = curva_fit(OMI_100mA,EOP_100mA,2);    % 100mA

% % Plota as curvas
% figure(1), %subplot(2,1,1)     
% plot(OMI_400mA, EOP_400mA,'bo','MarkerSize', 8), hold on
% plot(OMI_250mA, EOP_250mA,'r^','MarkerSize', 8)
% plot(OMI_100mA, EOP_100mA,'gdiamond','MarkerSize', 8)
% plot(OMI_400mA, EOP_400mA_fit,'b-')
% plot(OMI_250mA, EOP_250mA_fit,'r-')
% plot(OMI_100mA, EOP_100mA_fit,'g-')
% xlabel('Optical Modulation Index'), ylabel('Eye Opening Penalty [dB]')
% legend('I_{bias} = 400 mA', 'I_{bias} = 250 mA','I_{bias} = 100 mA')
% grid on;
% % axes('pos',[.45 .35 .3 .15])
% % imshow('./eyediagram_400mA_AFG_3p0V.png')
% 
% 
% 
% 
% 
% % Ibias = 400mA
% axInset = axes('Position', [0.07 0.75 0.30 0.16]);
% imshow('./eyediagram_400mA_AFG_3p0V.png', 'Parent', axInset);
% box(axInset, 'on');
% 
% annotation('textbox', [0.07 0.66 0.30 0.05], ...
%     'String', {'I_{bias} = 400 mA', 'OMI=0.6594'}, ...
%     'HorizontalAlignment', 'center', ...
%     'VerticalAlignment', 'middle', ...
%     'EdgeColor', 'none', ...
%     'Margin', 0, ...
%     'FontSize', 9);
% 
% 
% % Ibias = 250mA
% axInset = axes('Position', [0.23 0.73 0.30 0.16]);
% imshow('./eyediagram_250mA_AFG_3p0V.png', 'Parent', axInset);
% box(axInset, 'on');
% 
% annotation('textbox', [0.23 0.66 0.30 0.04], ...
%     'String', {'I_{bias} = 250 mA', 'OMI=0.6820'}, ...
%     'HorizontalAlignment', 'center', ...
%     'VerticalAlignment', 'middle', ...
%     'EdgeColor', 'none', ...
%     'Margin', 0, ...
%     'FontSize', 9);
% 
% 
% % Ibias = 100mA
% axInset = axes('Position', [0.39 0.73 0.30 0.16]);
% imshow('./eyediagram_100mA_AFG_3p0V.png', 'Parent', axInset);
% box(axInset, 'on');
% 
% annotation('textbox', [0.39 0.66 0.30 0.04], ...
%     'String', {'I_{bias} = 100 mA', 'OMI=0.7272'}, ...
%     'HorizontalAlignment', 'center', ...
%     'VerticalAlignment', 'middle', ...
%     'EdgeColor', 'none', ...
%     'Margin', 0, ...
%     'FontSize', 9);








% % Resultado SNR
SNR_400mA = [15.8867424565875,21.7260342559379,18.0687146936074,18.6202644830560,15.5613603988060,14.4295430654726];
SNR_250mA = [15.6032694944794,19.9251802142668,18.0099795339052,16.7991124199718,17.1742626046687,16.4255453020062];
SNR_100mA = [16.6223407853370,21.3908201580000,23.0113979232972,22.6907522088310,28.0062581473873,27.9418914291526];

% Curvas de Tendencia dos Resultados 
SNR_400mA_fit   = curva_fit(OMI_400mA,SNR_400mA,2);    % 400mA
SNR_250mA_fit   = curva_fit(OMI_250mA,SNR_250mA,2);    % 250mA
SNR_100mA_fit   = curva_fit(OMI_100mA,SNR_100mA,2);    % 100mA

% Plota as curvas
figure(2), %subplot(2,1,1)     
plot(OMI_400mA, SNR_400mA,'bo','MarkerSize', 8), hold on
plot(OMI_250mA, SNR_250mA,'r^','MarkerSize', 8)
plot(OMI_100mA, SNR_100mA,'gdiamond','MarkerSize', 8) 
plot(OMI_400mA, SNR_400mA_fit,'b-')
plot(OMI_250mA, SNR_250mA_fit,'r-')
plot(OMI_100mA, SNR_100mA_fit,'g-')
xlabel('Optical Modulation Index'), ylabel('Signal-to-Noise-Ratio [dB]')
legend('I_{bias} = 400 mA', 'I_{bias} = 250 mA','I_{bias} = 100 mA')
grid on;

% Ibias = 400mA
axInset = axes('Position', [0.07 0.75 0.30 0.16]);
imshow('./eyediagram_400mA_AFG_1p5V.png', 'Parent', axInset);
box(axInset, 'on');

annotation('textbox', [0.07 0.67 0.30 0.05], ...
    'String', {'I_{bias} = 400 mA', 'OMI=0.3297'}, ...
    'HorizontalAlignment', 'center', ...
    'VerticalAlignment', 'middle', ...
    'EdgeColor', 'none', ...
    'Margin', 0, ...
    'FontSize', 9);


% Ibias = 250mA
axInset = axes('Position', [0.23 0.735 0.30 0.16]);
imshow('./eyediagram_250mA_AFG_1p5V.png', 'Parent', axInset);
box(axInset, 'on');

annotation('textbox', [0.23 0.68 0.30 0.04], ...
    'String', {'I_{bias} = 250 mA', 'OMI=0.3410'}, ...
    'HorizontalAlignment', 'center', ...
    'VerticalAlignment', 'middle', ...
    'EdgeColor', 'none', ...
    'Margin', 0, ...
    'FontSize', 9);


% Ibias = 100mA
axInset = axes('Position', [0.39 0.735 0.30 0.16]);
imshow('./eyediagram_100mA_AFG_1p5V.png', 'Parent', axInset);
box(axInset, 'on');

annotation('textbox', [0.39 0.68 0.30 0.04], ...
    'String', {'I_{bias} = 100 mA', 'OMI=0.3636'}, ...
    'HorizontalAlignment', 'center', ...
    'VerticalAlignment', 'middle', ...
    'EdgeColor', 'none', ...
    'Margin', 0, ...
    'FontSize', 9);
