clc; clear;
addpath(genpath("../../main/model"));

if ~exist('./eop_ref', 'dir')
    mkdir('./eop_ref');
end

mdo3012 = Mdo3012Analyzer("USB0::0x0699::0x0408::C024549::INSTR");

try
    mdo3012.initiateDefaultConnection();

    params = ManchesterOokParameters();
    params.setBitRate(1000e3);

    encoder = ManchesterOokEncoder(params);

    honScale = 10000 / 10 / params.rxSampleRate;
    mdo3012.setMdoHorizontalScale(honScale);
    mdo3012.setAfgAmplitude(3.0); % Ajuste para a tensão de referência do seu B2B

    bitsTx    = randi([0 1], 1, params.recommendedBitNumber);
    txSignal  = encoder.generateBaseBandSignal(bitsTx);
    txSamples = txSignal.getSamples();

    mdo3012.writeSamples(txSignal);
    pause(0.5);

    rxSignal = mdo3012.readSamples(2);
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

    [Q_ref, EO_max_ref, EO_mean_ref] = calcularMetricasOlhoKlaas(synchSignal, params.bitRate);

    ref.Q_ref       = Q_ref;
    ref.EO_max_ref  = EO_max_ref;
    ref.EO_mean_ref = EO_mean_ref;
    save('./eop_ref/referencia_bancada.mat', 'ref', 'Q_ref', 'EO_max_ref', 'EO_mean_ref');

    fprintf('Referência B2B salva com sucesso!\n');
    fprintf('EO_max_ref = %.4f | EO_mean_ref = %.4f | Q_ref = %.2f (%.2f dB)\n', ...
            EO_max_ref, EO_mean_ref, Q_ref, 20*log10(Q_ref));

    mdo3012.disconnect();
catch ex
    fprintf("Erro: %s\n", ex.message);
    mdo3012.disconnect();
end


function [Q, EO_max, EO_mean] = calcularMetricasOlhoKlaas(synchSignal, bitRate)
    amostras = double(synchSignal.getSamples()).';
    amostras = amostras - mean(amostras); % Garante Vth = 0 centrado

    fs  = double(synchSignal.getSampleRate());
    sps = round(fs / bitRate);

    % Interpolação 50x idêntica ao klaas_eop_copy.m (Upsamp_Factor = 50)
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

    % Perfil de abertura pior caso (Eye_RX_max_vect) e médio (Eye_RX_mean_vect)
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
