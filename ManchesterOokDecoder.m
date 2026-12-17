classdef ManchesterOokDecoder < AbstractDecoder
    
    properties (Access = private)
        parameters
    end
    
    methods
        function obj = ManchesterOokDecoder(parameters)
            obj.parameters = parameters;
        end
        
        function bits = decodeBaseBandSignal(obj, signalInput)
            
            if(mod(obj.parameters.resampleFactor,2) ~= 0)
                ME = MException('ManchesterOokDecoder:decodeBaseBandSignal', ...
                    "The factor to resample the signal should be even.");
                throw(ME);
            end

            % CORREÇÃO: Trata tanto objeto Signal quanto vetor numeric (double)
            if isa(signalInput, 'Signal')
                samples = signalInput.getSamples();
            elseif isnumeric(signalInput)
                samples = signalInput;
            else
                error('ManchesterOokDecoder: Entradas devem ser um objeto Signal ou um vetor numerico.');
            end

            % Cálculo do fator de reamostragem
            resampleFactor = obj.parameters.resampleFactor / 2;
            
            % Integração sobre cada período de símbolo
            integratedSamples = intdump(samples, resampleFactor);
            
            % Garante que o comprimento seja par para o reshape
            if mod(length(integratedSamples), 2) ~= 0
                integratedSamples = integratedSamples(1:end-1);
            end
            
            % Reshape para processar pares de símbolos (Manchester: 01 -> 0, 10 -> 1)
            reshapedSamples = reshape(integratedSamples, 2, length(integratedSamples)/2);
            
            % Tomada de decisão diferencial
            bits = double(reshapedSamples(1,:) > reshapedSamples(2,:));
        end
    end
end